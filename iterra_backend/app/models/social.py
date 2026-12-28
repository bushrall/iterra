"""ORM models of favourites, blocks, reports and uploaded photos."""

from datetime import datetime

from sqlalchemy import JSON, CheckConstraint, DateTime, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class FavouriteRecord(Base):
    __tablename__ = "favourites"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id", ondelete="CASCADE"), primary_key=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class BlockRecord(Base):
    __tablename__ = "blocks"
    __table_args__ = (CheckConstraint("blocker_id <> blocked_id", name="ck_blocks_two_people"),)

    blocker_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    blocked_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class ReportRecord(Base):
    __tablename__ = "reports"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    reporter_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    target: Mapped[str] = mapped_column(String(16), nullable=False)  # listing, person, handover
    listing_id: Mapped[int | None] = mapped_column(ForeignKey("listings.id"))
    user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    reason: Mapped[str] = mapped_column(String(32), nullable=False)
    details: Mapped[str] = mapped_column(String(1000), nullable=False, default="")
    # submitted ("received" in rows from before moderation), under_review,
    # action_required, resolved, dismissed
    status: Mapped[str] = mapped_column(String(16), nullable=False, default="submitted", index=True)
    conversation_id: Mapped[int | None] = mapped_column(
        ForeignKey("conversations.id", name="fk_reports_conversation_id")
    )
    # What the listing, the profile and the conversation said when they were
    # reported: a later edit or deletion does not erase it.
    evidence: Mapped[dict | None] = mapped_column(JSON)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class UploadRecord(Base):
    """A photo stored on Cloudinary and who sent it. `unused_since` is set
    while no listing, profile or message uses it; the clean-up deletes photos
    that stay unused for a long time and sets `deleted_at`."""

    __tablename__ = "uploads"

    public_id: Mapped[str] = mapped_column(String(255), primary_key=True)
    secure_url: Mapped[str] = mapped_column(String(500), nullable=False, unique=True)
    owner_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    unused_since: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
