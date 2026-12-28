"""Which decisions can be appealed, and until when."""

from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.models.moderation import AppealRecord, ModerationActionRecord

# Shorter than the time unused photos are kept (30 days), so that a listing
# removed by mistake can come back with its photos.
APPEAL_DAYS = 14
APPEALABLE = ("warn", "remove_listing", "restrict", "suspend", "disable")


def can_appeal(action: ModerationActionRecord) -> bool:
    return action.action in APPEALABLE and utcnow() - as_utc(action.created_at) < timedelta(days=APPEAL_DAYS)


def last_suspension(db: Session, user_id: int) -> ModerationActionRecord | None:
    return db.scalar(
        select(ModerationActionRecord)
        .where(ModerationActionRecord.user_id == user_id, ModerationActionRecord.action.in_(("suspend", "disable")))
        .order_by(ModerationActionRecord.id.desc())
        .limit(1)
    )


def suspension(db: Session, user_id: int) -> dict:
    """Told to a suspended person who tries to sign in."""
    action = last_suspension(db, user_id)
    if action is None:
        return {}
    appeal = db.scalar(select(AppealRecord).where(AppealRecord.action_id == action.id))
    return {
        "reason": action.reason or "other",
        "appeal": {"status": appeal.status, "answer": appeal.answer} if appeal else None,
        "can_appeal": appeal is None and can_appeal(action),
    }
