"""ORM model of the listings somebody is still writing."""

from datetime import datetime

from sqlalchemy import JSON, DateTime, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class DraftRecord(Base):
    """A draft lives apart from the listings, so nothing that reads listings
    (feed, search, profiles, recommendations) can ever show it."""

    __tablename__ = "listing_drafts"

    owner_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    # Chosen by the phone that started the draft.
    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    content: Mapped[dict] = mapped_column(JSON, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    # When the person last changed it, by the phone's clock: the newer one wins.
    edited_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, index=True)
