"""ORM models of accounts: users and their sessions."""

from datetime import datetime

from sqlalchemy import JSON, Boolean, DateTime, ForeignKey, Integer, String, false
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import as_utc, utcnow
from app.database import Base


class UserRecord(Base):
    """A member. `email` is private: only GET /me returns it, to its owner."""

    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    # Stored in lower case. Null once the account is deleted.
    email: Mapped[str | None] = mapped_column(String(254), unique=True)
    username: Mapped[str] = mapped_column(String(24), nullable=False, unique=True)
    display_name: Mapped[str] = mapped_column(String(60), nullable=False)
    # "none" for an account made with Google that never chose a password.
    password_hash: Mapped[str] = mapped_column(String(200), nullable=False)
    # When the person proved that the address is theirs.
    email_verified_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # True for accounts created since verification exists: they must verify
    # before they publish, write or reserve. Older accounts are only invited to.
    must_verify_email: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False, server_default=false())
    # Google's permanent number of the linked Google account.
    google_sub: Mapped[str | None] = mapped_column(String(64), unique=True, index=True)
    wilaya_id: Mapped[str] = mapped_column(String(32), nullable=False)
    bio: Mapped[str] = mapped_column(String(300), nullable=False, default="")
    avatar_url: Mapped[str | None] = mapped_column(String(500))
    # Language of the notifications sent to this person.
    language: Mapped[str] = mapped_column(String(2), nullable=False, default="en")
    contact_policy: Mapped[str] = mapped_column(String(16), nullable=False, default="anyone")
    # Chosen at the start: {"categories": [...], "min_price": n, "max_price": n}.
    # What the first recommendations are made from.
    interests: Mapped[dict | None] = mapped_column(JSON(none_as_null=True))
    # Push channels switched off, e.g. ["messages"].
    muted_channels: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    quiet_hours: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    failed_logins: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    locked_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # Moderation. Restricted: may browse, not publish or write. Suspended:
    # signed out, listings hidden. `suspended_until` empty: permanently.
    restricted_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    suspended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), index=True)
    suspended_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    def is_suspended(self) -> bool:
        return self.suspended_at is not None and (
            self.suspended_until is None or as_utc(self.suspended_until) > utcnow()
        )

    def is_restricted(self) -> bool:
        return self.restricted_until is not None and as_utc(self.restricted_until) > utcnow()


class AuthSessionRecord(Base):
    """One signed-in phone. Deleting the row signs it out."""

    __tablename__ = "auth_sessions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    token_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    last_used_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, index=True)
