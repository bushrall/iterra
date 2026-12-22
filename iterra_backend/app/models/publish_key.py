"""ORM model of the publish_keys table (idempotent POST /listings)."""

from datetime import datetime, timezone

from sqlalchemy import DateTime, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class PublishKeyRecord(Base):
    """Remembers which listing an `Idempotency-Key` created, so the app can
    safely send the same publication again after a lost answer.

    A separate table (instead of a new column on `listings`) so existing
    databases get it from `create_all` without a migration."""

    __tablename__ = "publish_keys"

    key: Mapped[str] = mapped_column(String(64), primary_key=True)
    listing_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("listings.id", ondelete="CASCADE"), nullable=False, index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utcnow)
