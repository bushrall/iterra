"""ORM models of accounts: users and their sessions."""

from datetime import datetime

from sqlalchemy import JSON, Boolean, DateTime, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class UserRecord(Base):
    """A member. `email` is private: only GET /me returns it, to its owner."""

    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    # Stored in lower case. Null once the account is deleted.
    email: Mapped[str | None] = mapped_column(String(254), unique=True)
    username: Mapped[str] = mapped_column(String(24), nullable=False, unique=True)
    display_name: Mapped[str] = mapped_column(String(60), nullable=False)
    password_hash: Mapped[str] = mapped_column(String(200), nullable=False)
    wilaya_id: Mapped[str] = mapped_column(String(32), nullable=False)
    bio: Mapped[str] = mapped_column(String(300), nullable=False, default="")
    avatar_url: Mapped[str | None] = mapped_column(String(500))
    # Language of the notifications sent to this person.
    language: Mapped[str] = mapped_column(String(2), nullable=False, default="en")
    contact_policy: Mapped[str] = mapped_column(String(16), nullable=False, default="anyone")
    # Push channels switched off, e.g. ["messages"].
    muted_channels: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    quiet_hours: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    failed_logins: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    locked_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class AuthSessionRecord(Base):
    """One signed-in phone. Deleting the row signs it out."""

    __tablename__ = "auth_sessions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    last_used_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, index=True)
