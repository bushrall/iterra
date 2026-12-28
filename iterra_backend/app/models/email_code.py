"""ORM model of the one-time codes sent by email."""

from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Index, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class EmailCodeRecord(Base):
    """Only a salted hash of the code is kept. A code works once, for a short
    time and for a few attempts; asking for a new one ends the previous one."""

    __tablename__ = "email_codes"
    __table_args__ = (Index("ix_email_codes_user_id_purpose", "user_id", "purpose"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    purpose: Mapped[str] = mapped_column(String(16), nullable=False)  # verify, reset
    code_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    code_salt: Mapped[str] = mapped_column(String(32), nullable=False)
    attempts_left: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # Used, or replaced by a newer code.
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
