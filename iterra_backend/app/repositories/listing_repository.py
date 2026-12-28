"""Database access for listings. No HTTP or validation logic here."""

from collections.abc import Iterable
from dataclasses import dataclass, field

from sqlalchemy import Select, and_, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.listing import ListingRecord
from app.models.publish_key import PublishKeyRecord
from app.models.social import FavouriteRecord
from app.models.stock import StockMovementRecord
from app.models.variant import VariantRecord
from app.repositories.user_repository import blocked_with, suspended_ids


class DuplicatePublishKey(Exception):
    """Another request stored a listing with the same key first."""


@dataclass(frozen=True)
class ListingFilter:
    """What GET /listings can filter by. Empty means no restriction."""

    text: str = ""
    category_ids: tuple[str, ...] = ()
    wilaya_ids: tuple[str, ...] = ()
    conditions: tuple[str, ...] = ()
    min_price: int | None = None
    max_price: int | None = None
    section: str | None = None
    sort: str = "newest"
    statuses: tuple[str, ...] = field(default=("active", "reserved"))
    # Who is looking: people blocked in either direction see nothing of each
    # other. None: somebody who is not signed in.
    viewer_id: int | None = None


_ORDER = {
    "newest": (ListingRecord.created_at.desc(), ListingRecord.id.desc()),
    "price_low": (ListingRecord.price.asc(), ListingRecord.id.desc()),
    "price_high": (ListingRecord.price.desc(), ListingRecord.id.desc()),
}


class ListingRepository:
    def __init__(self, db: Session) -> None:
        self.db = db

    @staticmethod
    def apply(query: Select, f: ListingFilter) -> Select:
        # Listings without an owner date from before accounts existed: nobody
        # could answer a buyer, so they are kept but not offered.
        query = query.where(ListingRecord.owner_id.is_not(None), ListingRecord.status.in_(f.statuses))
        query = query.where(ListingRecord.owner_id.not_in(suspended_ids()))
        if f.viewer_id is not None:
            query = query.where(ListingRecord.owner_id.not_in(blocked_with(f.viewer_id)))
        for word in f.text.split()[:8]:
            query = query.where(
                or_(
                    ListingRecord.title.icontains(word, autoescape=True),
                    ListingRecord.description.icontains(word, autoescape=True),
                )
            )
        if f.category_ids:
            query = query.where(ListingRecord.category_id.in_(f.category_ids))
        if f.section is not None:
            query = query.where(ListingRecord.section == f.section)
        if f.wilaya_ids:
            query = query.where(ListingRecord.wilaya_id.in_(f.wilaya_ids))
        if f.conditions:
            query = query.where(ListingRecord.condition.in_(f.conditions))
        if f.min_price is not None:
            query = query.where(ListingRecord.price >= f.min_price)
        if f.max_price is not None:
            query = query.where(ListingRecord.price <= f.max_price)
        return query

    def search(self, f: ListingFilter, *, limit: int, offset: int) -> list[ListingRecord]:
        query = self.apply(select(ListingRecord), f).order_by(*_ORDER[f.sort]).limit(limit).offset(offset)
        return list(self.db.scalars(query))

    def count(self, f: ListingFilter) -> int:
        return self.db.scalar(self.apply(select(func.count()).select_from(ListingRecord), f)) or 0

    def by_id(self, listing_id: int) -> ListingRecord | None:
        return self.db.get(ListingRecord, listing_id)

    def lock(self, listing_id: int) -> ListingRecord | None:
        return self.db.scalar(
            select(ListingRecord)
            .where(ListingRecord.id == listing_id)
            .with_for_update(key_share=True)
            .execution_options(populate_existing=True)
        )

    def by_ids(self, listing_ids: Iterable[int]) -> list[ListingRecord]:
        return list(self.db.scalars(select(ListingRecord).where(ListingRecord.id.in_(set(listing_ids)))))

    def of_owner(self, owner_id: int, statuses: tuple[str, ...]) -> list[ListingRecord]:
        return list(
            self.db.scalars(
                select(ListingRecord)
                .where(ListingRecord.owner_id == owner_id, ListingRecord.status.in_(statuses))
                .order_by(ListingRecord.created_at.desc(), ListingRecord.id.desc())
            )
        )

    # ---- Publishing ----
    def by_publish_key(self, key: str) -> ListingRecord | None:
        """The listing an earlier request with this Idempotency-Key created."""
        query = select(ListingRecord).join(PublishKeyRecord, PublishKeyRecord.listing_id == ListingRecord.id)
        return self.db.scalar(query.where(PublishKeyRecord.key == key))

    def add(
        self, record: ListingRecord, *, variants: Iterable[VariantRecord] = (), publish_key: str | None = None
    ) -> ListingRecord:
        """Inserts [record] (with its variants and its publish key, in the same transaction)
        and commits. Rolls back and re-raises on failure; a key already
        used raises DuplicatePublishKey."""
        try:
            self.db.add(record)
            self.db.flush()
            variants = list(variants)
            for variant in variants:
                variant.listing_id = record.id
            self.db.add_all(variants)
            self.db.flush()
            for variant_id, units in [(v.id, v.quantity) for v in variants if v.quantity] or [(None, record.quantity)]:
                self.db.add(
                    StockMovementRecord(
                        listing_id=record.id,
                        variant_id=variant_id,
                        kind="published",
                        units=units,
                        available=units,
                        actor_id=record.owner_id,
                    )
                )
            if publish_key is not None:
                self.db.add(PublishKeyRecord(key=publish_key, listing_id=record.id))
            self.db.commit()
        except IntegrityError:
            self.db.rollback()
            if publish_key is not None and self.by_publish_key(publish_key) is not None:
                raise DuplicatePublishKey(publish_key) from None
            raise
        except Exception:
            self.db.rollback()
            raise
        self.db.refresh(record)
        return record

    # ---- Favourites ----
    def favourite_counts(self, listing_ids: Iterable[int]) -> dict[int, int]:
        rows = self.db.execute(
            select(FavouriteRecord.listing_id, func.count())
            .where(FavouriteRecord.listing_id.in_(set(listing_ids)))
            .group_by(FavouriteRecord.listing_id)
        )
        return {row[0]: row[1] for row in rows}

    def favourites_of(self, user_id: int) -> list[ListingRecord]:
        return list(
            self.db.scalars(
                select(ListingRecord)
                .join(FavouriteRecord, FavouriteRecord.listing_id == ListingRecord.id)
                .where(
                    FavouriteRecord.user_id == user_id,
                    ListingRecord.status != "removed",
                    or_(
                        ListingRecord.owner_id.is_(None),
                        and_(
                            ListingRecord.owner_id.not_in(blocked_with(user_id)),
                            ListingRecord.owner_id.not_in(suspended_ids()),
                        ),
                    ),
                )
                .order_by(FavouriteRecord.created_at.desc(), ListingRecord.id.desc())
            )
        )

    def people_who_saved(self, listing_id: int) -> list[int]:
        """Everyone who saved it and may still see it."""
        listing = self.by_id(listing_id)
        query = select(FavouriteRecord.user_id).where(FavouriteRecord.listing_id == listing_id)
        if listing is not None and listing.owner_id is not None:
            query = query.where(FavouriteRecord.user_id.not_in(blocked_with(listing.owner_id)))
        return list(self.db.scalars(query))
