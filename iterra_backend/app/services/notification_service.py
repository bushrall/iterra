"""Notifications: written with the event, listed in the app, pushed later."""

import logging

from sqlalchemy import delete, func, or_, select, update
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.models.deal import ReservationRecord
from app.models.notification import DeviceTokenRecord, NotificationRecord
from app.models.user import UserRecord
from app.models.variant import VariantRecord
from app.repositories.user_repository import blocked_with
from app.schemas.notification import DeviceRegistration, NotificationPage, NotificationRead

logger = logging.getLogger("iterra.notifications")

# Which switch of the settings page controls each kind.
CHANNELS: dict[str, str] = {
    "message": "messages",
    "offer_received": "offers",
    "offer_countered": "offers",
    "offer_accepted": "offers",
    "offer_declined": "offers",
    "offer_withdrawn": "offers",
    "offer_expired": "offers",
    # Somebody wants one of my items.
    "reservation_requested": "requests",
    "reservation_request_cancelled": "requests",
    # What became of a reservation. (reservation_created: rows from before
    # the seller had to accept.)
    "reservation_created": "reservations",
    "reservation_confirmed": "reservations",
    "reservation_rejected": "reservations",
    "reservation_unavailable": "reservations",
    "reservation_not_enough": "reservations",
    "reservation_request_expired": "reservations",
    "reservation_cancelled": "reservations",
    "reservation_expired": "reservations",
    "meeting_suggested": "reservations",
    "meeting_agreed": "reservations",
    "meeting_declined": "reservations",
    "handover_completed": "handovers",
    "review_received": "handovers",
    "price_drop": "priceDrops",
    # My account and my reports.
    "report_updated": "account",
    "account_warning": "account",
    "account_restricted": "account",
    "account_reinstated": "account",
    "listing_taken_down": "account",
    "listing_restored": "account",
    "account_suspended": "account",
    "account_disabled": "account",
    "appeal_accepted": "account",
    "appeal_rejected": "account",
    # For the owner.
    "appeal_received": "account",
}
# News a person must still get about somebody they no longer see.
_KEPT_AFTER_BLOCK = ("reservation_cancelled", "reservation_rejected")


class NotificationService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def notify(
        self,
        user_id: int,
        kind: str,
        *,
        actor: UserRecord | None = None,
        listing=None,
        conversation_id: int | None = None,
        handover_id: int | None = None,
        reservation: ReservationRecord | None = None,
        variant: VariantRecord | None = None,
        **params,
    ) -> None:
        """Adds a notification to the current transaction (the caller commits)."""
        if actor is not None:
            params["name"] = actor.display_name
        if listing is not None:
            params["title"] = listing.title
        quantity = 1
        if reservation is not None:
            quantity, variant = reservation.quantity, reservation.variant
        if variant is not None:
            params["variant"] = {"size": variant.size, "color": variant.color}
        if quantity > 1:  # "2 × Oak chair" reads the same in every language
            params["quantity"] = quantity
            params["title"] = f"{quantity} × {params.get('title', '')}"
        self._db.add(
            NotificationRecord(
                user_id=user_id,
                kind=kind,
                channel=CHANNELS[kind],
                actor_id=actor.id if actor else None,
                listing_id=listing.id if listing else None,
                conversation_id=conversation_id,
                handover_id=handover_id,
                params=params,
            )
        )

    def page(self, user_id: int, *, before_id: int | None, limit: int) -> NotificationPage:
        # Chat messages have their own unread count in the inbox.
        mine = (NotificationRecord.user_id == user_id, NotificationRecord.kind != "message")
        blocked = or_(
            NotificationRecord.actor_id.is_(None),
            NotificationRecord.actor_id.not_in(blocked_with(user_id)),
            NotificationRecord.kind.in_(_KEPT_AFTER_BLOCK),
        )
        mine = (*mine, blocked)
        query = select(NotificationRecord).where(*mine)
        if before_id is not None:
            query = query.where(NotificationRecord.id < before_id)
        rows = self._db.scalars(query.order_by(NotificationRecord.id.desc()).limit(limit))
        unread = self._db.scalar(
            select(func.count()).select_from(NotificationRecord).where(*mine, NotificationRecord.read_at.is_(None))
        )
        return NotificationPage(items=[NotificationRead.model_validate(r) for r in rows], unread_count=unread or 0)

    def mark_read(self, user_id: int, ids: list[int] | None) -> None:
        query = (
            update(NotificationRecord)
            .where(NotificationRecord.user_id == user_id, NotificationRecord.read_at.is_(None))
            .values(read_at=utcnow())
        )
        if ids is not None:
            query = query.where(NotificationRecord.id.in_(ids))
        self._db.execute(query)
        self._db.commit()

    def silence_between(self, a: int, b: int) -> None:
        """What still waits to be pushed between two people who are now blocked."""
        self._db.execute(
            update(NotificationRecord)
            .where(
                NotificationRecord.push_status == "pending",
                NotificationRecord.kind.not_in(_KEPT_AFTER_BLOCK),
                or_(
                    (NotificationRecord.user_id == a) & (NotificationRecord.actor_id == b),
                    (NotificationRecord.user_id == b) & (NotificationRecord.actor_id == a),
                ),
            )
            .values(push_status="skipped")
        )

    def messages_were_read(self, user_id: int, conversation_id: int) -> None:
        """No push for a message already read in the app (the caller commits)."""
        self._db.execute(
            update(NotificationRecord)
            .where(
                NotificationRecord.user_id == user_id,
                NotificationRecord.conversation_id == conversation_id,
                NotificationRecord.kind == "message",
                NotificationRecord.read_at.is_(None),
            )
            .values(read_at=utcnow())
        )

    def register_device(self, user_id: int, session_id: int, data: DeviceRegistration) -> None:
        """A phone belongs to the last account that signed in on it, and has
        one token: a new one replaces the one Google retired."""
        self._db.execute(
            delete(DeviceTokenRecord).where(
                DeviceTokenRecord.session_id == session_id, DeviceTokenRecord.token != data.token
            )
        )
        self._db.merge(
            DeviceTokenRecord(
                token=data.token, user_id=user_id, session_id=session_id, platform=data.platform, updated_at=utcnow()
            )
        )
        self._db.commit()
