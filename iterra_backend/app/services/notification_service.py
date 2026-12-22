"""Notifications: written with the event, listed in the app, pushed later."""

import logging

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.models.notification import DeviceTokenRecord, NotificationRecord
from app.models.user import UserRecord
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
    "reservation_created": "reservations",
    "reservation_cancelled": "reservations",
    "reservation_expired": "reservations",
    "meeting_suggested": "reservations",
    "meeting_agreed": "reservations",
    "meeting_declined": "reservations",
    "handover_completed": "handovers",
    "review_received": "handovers",
    "price_drop": "priceDrops",
}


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
        **params,
    ) -> None:
        """Adds a notification to the current transaction (the caller commits)."""
        if actor is not None:
            params["name"] = actor.display_name
        if listing is not None:
            params["title"] = listing.title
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

    def register_device(self, user_id: int, session_id: int, data: DeviceRegistration) -> None:
        """A phone belongs to the last account that signed in on it."""
        self._db.merge(
            DeviceTokenRecord(
                token=data.token, user_id=user_id, session_id=session_id, platform=data.platform, updated_at=utcnow()
            )
        )
        self._db.commit()
