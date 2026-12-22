"""ORM models of notifications and of the phones that receive them."""

from datetime import datetime

from sqlalchemy import JSON, DateTime, ForeignKey, Index, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class NotificationRecord(Base):
    """Written in the same transaction as the event it describes, so a
    notification exists if and only if the event happened. The push columns
    are the delivery queue read by app.services.worker."""

    __tablename__ = "notifications"
    __table_args__ = (
        Index("ix_notifications_user_id_id", "user_id", "id"),
        Index("ix_notifications_push_queue", "push_status", "push_next_at"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    kind: Mapped[str] = mapped_column(String(32), nullable=False)
    channel: Mapped[str] = mapped_column(String(16), nullable=False)
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    listing_id: Mapped[int | None] = mapped_column(ForeignKey("listings.id"))
    conversation_id: Mapped[int | None] = mapped_column(ForeignKey("conversations.id"))
    handover_id: Mapped[int | None] = mapped_column(ForeignKey("handovers.id"))
    # Values shown in the text: {"name": ..., "title": ..., "amount": ...}.
    params: Mapped[dict] = mapped_column(JSON, nullable=False, default=dict)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    read_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # pending, sent, skipped (muted or no phone), failed (gave up)
    push_status: Mapped[str] = mapped_column(String(16), nullable=False, default="pending")
    push_attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    push_next_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class DeviceTokenRecord(Base):
    """An FCM token, tied to the session that registered it: signing out
    stops the notifications of that phone."""

    __tablename__ = "device_tokens"

    token: Mapped[str] = mapped_column(String(512), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    session_id: Mapped[int] = mapped_column(
        ForeignKey("auth_sessions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    platform: Mapped[str] = mapped_column(String(16), nullable=False, default="android")
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
