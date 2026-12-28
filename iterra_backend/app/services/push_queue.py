"""Delivers the notifications waiting in the database.

The queue is the `notifications` table itself, so nothing is lost when the
server restarts. A row is claimed before it is sent; if the server stops in
between, the claim runs out and the row is sent later. A phone may then, very
rarely, show the same notification twice, but it never misses one.
"""

import logging
from datetime import datetime, timedelta

from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.models.notification import DeviceTokenRecord, NotificationRecord
from app.models.user import UserRecord
from app.services.push_sender import PushResult, PushSender
from app.services.push_texts import push_text

logger = logging.getLogger("iterra.push")

# Wait after each failed attempt; when the list ends, the row has failed.
RETRY_DELAYS = (timedelta(seconds=30), timedelta(minutes=2), timedelta(minutes=10), timedelta(hours=1))
CLAIM = timedelta(minutes=2)
# Older news is not worth a sound on the phone. It stays in the app's list.
STALE = timedelta(hours=24)
# Algeria is one hour ahead of UTC all year round.
ALGERIA = timedelta(hours=1)
QUIET_FROM, QUIET_TO = 22, 8


def quiet_until(now: datetime) -> datetime | None:
    """The end of the night in Algeria if `now` is in it, else None."""
    local = now + ALGERIA
    if QUIET_TO <= local.hour < QUIET_FROM:
        return None
    end = local.replace(hour=QUIET_TO, minute=0, second=0, microsecond=0)
    if local.hour >= QUIET_FROM:
        end += timedelta(days=1)
    return end - ALGERIA


class PushQueue:
    def __init__(self, db: Session, sender: PushSender | None) -> None:
        self._db = db
        self._sender = sender

    def deliver(self, *, limit: int = 50) -> int:
        """Handles what is due. Returns how many rows were handled."""
        now = utcnow()
        self._db.execute(
            update(NotificationRecord)
            .where(NotificationRecord.push_status == "pending", NotificationRecord.created_at < now - STALE)
            .values(push_status="skipped")
        )
        self._db.commit()
        if self._sender is None:
            return 0
        rows = list(
            self._db.scalars(
                select(NotificationRecord)
                .where(NotificationRecord.push_status == "pending", NotificationRecord.push_next_at <= now)
                .order_by(NotificationRecord.id)
                .limit(limit)
                .with_for_update(skip_locked=True)
            )
        )
        for row in rows:
            row.push_next_at = now + CLAIM
        self._db.commit()  # claimed: no lock is held while Google answers
        for row in rows:
            self._deliver_one(row, now)
            self._db.commit()
        return len(rows)

    def _deliver_one(self, row: NotificationRecord, now: datetime) -> None:
        user = self._db.get(UserRecord, row.user_id)
        tokens = list(self._db.scalars(select(DeviceTokenRecord).where(DeviceTokenRecord.user_id == row.user_id)))
        if user is None or not tokens or row.channel in user.muted_channels or row.read_at is not None:
            row.push_status = "skipped"
            return
        if user.quiet_hours and (morning := quiet_until(now)) is not None:
            row.push_next_at = morning
            return
        title, body = push_text(row.kind, user.language, row.params)
        data = {"kind": row.kind, "notification_id": str(row.id)}
        for name in ("conversation_id", "listing_id", "handover_id"):
            value = getattr(row, name)
            if value is not None:
                data[name] = str(value)
        # Two pushes with the same tag replace each other on the phone: a retry
        # is never shown twice, and a conversation keeps one line.
        tag = f"chat-{row.conversation_id}" if row.kind == "message" else f"news-{row.id}"
        assert self._sender is not None
        results = []
        for device in tokens:
            result = self._sender.send(device.token, title=title, body=body, data=data, tag=tag)
            if result is PushResult.UNREGISTERED:
                self._db.delete(device)
            results.append(result)
        if PushResult.SENT in results:
            row.push_status = "sent"
        elif PushResult.RETRY in results:
            row.push_attempts += 1
            if row.push_attempts > len(RETRY_DELAYS):
                row.push_status = "failed"
            else:
                row.push_next_at = utcnow() + RETRY_DELAYS[row.push_attempts - 1]
        else:
            row.push_status = "failed" if PushResult.REJECTED in results else "skipped"

    def next_due(self) -> datetime | None:
        """When the earliest waiting notification should be sent."""
        if self._sender is None:
            return None
        due = self._db.scalar(
            select(NotificationRecord.push_next_at)
            .where(NotificationRecord.push_status == "pending")
            .order_by(NotificationRecord.push_next_at)
            .limit(1)
        )
        return as_utc(due) if due else None
