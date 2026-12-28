"""How many units of a listing are left. The only place that decides it.

    available = quantity - reserved - sold

`quantity` is stored on the listing: every unit the seller has offered so far.
The other two are counted from the reservations themselves (confirmed ones hold
their units, completed ones sold them), so the figures can never disagree with
the deals. A request that waits for the seller holds nothing.

A listing with sizes or colors is counted the same way, one variant at a time:
its own figures are the sums of theirs.

Every method that changes something expects the listing to be locked, so two
changes of the same stock always happen one after the other.
"""

from collections.abc import Iterable
from dataclasses import dataclass, field

from sqlalchemy import case, func, select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.reference import ListingStatus
from app.models.deal import ReservationRecord
from app.models.listing import ListingRecord
from app.models.stock import StockMovementRecord
from app.models.variant import VariantRecord


@dataclass(frozen=True)
class Stock:
    quantity: int
    reserved: int = 0
    sold: int = 0
    # By variant id; empty when the listing offers no choice.
    variants: "dict[int, Stock]" = field(default_factory=dict)

    @property
    def available(self) -> int:
        return max(0, self.quantity - self.reserved - self.sold)

    def left(self, variant_id: int | None) -> int:
        """What is left of one variant, or of the listing."""
        if variant_id is None:
            return self.available
        return self.variants[variant_id].available if variant_id in self.variants else 0

    @property
    def status(self) -> str:
        """Of a listing that is not taken down. Units that are only held may
        come back, so the listing is sold out once nothing is held either."""
        if self.available > 0:
            return ListingStatus.ACTIVE.value
        return ListingStatus.RESERVED.value if self.reserved > 0 else ListingStatus.SOLD.value


def availability(status: str, available: int) -> str:
    """What buyers are told. The one threshold is ITERRA_FEW_LEFT_MAX."""
    if status == ListingStatus.REMOVED.value:
        return "removed"
    if status == ListingStatus.RESERVED.value:
        return "reserved"
    if status == ListingStatus.SOLD.value or available <= 0:
        return "sold_out"
    if available == 1:
        return "last_item"
    return "few_left" if available <= get_settings().few_left_max else "available"


class StockService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def of(self, listings: Iterable[ListingRecord]) -> dict[int, Stock]:
        listings = list(listings)

        def units(status: str):
            return func.coalesce(func.sum(case((ReservationRecord.status == status, ReservationRecord.quantity), else_=0)), 0)

        rows = self._db.execute(
            select(ReservationRecord.listing_id, ReservationRecord.variant_id, units("active"), units("completed"))
            .where(
                ReservationRecord.listing_id.in_({r.id for r in listings}),
                ReservationRecord.status.in_(("active", "completed")),
            )
            .group_by(ReservationRecord.listing_id, ReservationRecord.variant_id)
        )
        used: dict[int, dict[int | None, tuple[int, int]]] = {}
        for listing_id, variant_id, reserved, sold in rows:
            used.setdefault(listing_id, {})[variant_id] = (int(reserved), int(sold))
        variants = self.variants(listings)
        result = {}
        for r in listings:
            mine = used.get(r.id, {})
            result[r.id] = Stock(
                r.quantity,
                reserved=sum(reserved for reserved, _ in mine.values()),
                sold=sum(sold for _, sold in mine.values()),
                variants={v.id: Stock(v.quantity, *mine.get(v.id, (0, 0))) for v in variants.get(r.id, ())},
            )
        return result

    def variants(self, listings: Iterable[ListingRecord]) -> dict[int, list[VariantRecord]]:
        """The choices of each listing that has some, in the seller's order."""
        result: dict[int, list[VariantRecord]] = {}
        for v in self._db.scalars(
            select(VariantRecord)
            .where(VariantRecord.listing_id.in_({r.id for r in listings}))
            .order_by(VariantRecord.listing_id, VariantRecord.position, VariantRecord.id)
        ):
            result.setdefault(v.listing_id, []).append(v)
        return result

    def available(self, listing: ListingRecord, variant_id: int | None = None) -> int:
        self._db.flush()
        return self.of([listing])[listing.id].left(variant_id)

    def settle(
        self,
        listing: ListingRecord,
        kind: str,
        units: int,
        *,
        reservation: ReservationRecord | None = None,
        variant_id: int | None = None,
        actor_id: int | None = None,
    ) -> Stock:
        """After a change, in the same transaction: gives the listing the
        status its stock calls for and writes the change down."""
        self._db.flush()
        stock = self.of([listing])[listing.id]
        if listing.status != ListingStatus.REMOVED.value:
            listing.status = stock.status
        if reservation is not None:
            variant_id = reservation.variant_id
        self._db.add(
            StockMovementRecord(
                listing_id=listing.id,
                variant_id=variant_id,
                kind=kind,
                units=units,
                available=stock.left(variant_id),
                reservation_id=reservation.id if reservation else None,
                actor_id=actor_id,
            )
        )
        return stock

    def history(self, listing_id: int, *, limit: int = 100) -> list[StockMovementRecord]:
        """Newest first."""
        return list(
            self._db.scalars(
                select(StockMovementRecord)
                .where(StockMovementRecord.listing_id == listing_id)
                .order_by(StockMovementRecord.id.desc())
                .limit(limit)
            )
        )
