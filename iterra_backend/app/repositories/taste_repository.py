"""Database access shared by what changes somebody's recommendations."""

from sqlalchemy import update
from sqlalchemy.orm import Session

from app.models.taste import TasteRecord


def mark_outdated(db: Session, user_id: int) -> None:
    """Something that matters happened: the next feed of this person is a new
    one (the caller commits)."""
    db.execute(update(TasteRecord).where(TasteRecord.user_id == user_id).values(stale=True))
