"""Accounts, sessions and profiles."""

import re
import secrets
import unicodedata
from collections.abc import Iterable
from datetime import timedelta

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.core.errors import ApiError, conflict, invalid, not_found
from app.core.security import (
    hash_password,
    hash_token,
    new_session_token,
    verify_password,
    waste_time_like_a_login,
)
from app.models.social import BlockRecord
from app.models.user import AuthSessionRecord, UserRecord
from app.repositories.user_repository import UserRepository
from app.schemas.user import AuthResult, Me, ProfileUpdate, PublicProfile, PublicUser, RegisterRequest
from app.services.upload_registry import UploadRegistry

SESSION_LIFETIME = timedelta(days=30)
# A session in use is extended, but its row is written at most this often.
SESSION_REFRESH = timedelta(hours=12)
MAX_FAILED_LOGINS = 8
LOCK_TIME = timedelta(minutes=15)

DELETED_NAME = "Deleted account"


class UserService:
    def __init__(self, db: Session, *, image_url_prefix: str | None = None) -> None:
        self._db = db
        self._users = UserRepository(db)
        self._uploads = UploadRegistry(db, image_url_prefix)

    # ---- Registration and login ----
    def register(self, data: RegisterRequest) -> AuthResult:
        if self._users.by_email(data.email) is not None:
            raise conflict("email_taken", "An account already uses this email.")
        if data.username and self._users.username_taken(data.username):
            raise conflict("username_taken", "This username is already taken.")
        user = UserRecord(
            email=data.email,
            username=data.username or self._free_username(data.display_name),
            display_name=data.display_name,
            password_hash=hash_password(data.password),
            wilaya_id=data.wilaya_id,
            language=data.language,
        )
        self._db.add(user)
        try:
            self._db.flush()
        except IntegrityError:
            # Someone took the email or username since the checks above.
            self._db.rollback()
            taken = "email_taken" if self._users.by_email(data.email) else "username_taken"
            raise conflict(taken, "This email or username was just taken.") from None
        return self._open_session(user)

    def login(self, email: str, password: str) -> AuthResult:
        wrong = ApiError(401, "invalid_credentials", "Wrong email or password.")
        user = self._users.by_email(email.strip().lower())
        if user is None:
            waste_time_like_a_login(password)
            raise wrong
        if user.locked_until is not None and as_utc(user.locked_until) > utcnow():
            raise ApiError(429, "too_many_attempts", "Too many attempts. Try again later.")
        if not verify_password(password, user.password_hash):
            user = self._users.lock(user.id)
            user.failed_logins += 1
            if user.failed_logins >= MAX_FAILED_LOGINS:
                user.failed_logins = 0
                user.locked_until = utcnow() + LOCK_TIME
            self._db.commit()
            raise wrong
        user.failed_logins = 0
        user.locked_until = None
        return self._open_session(user)

    def _open_session(self, user: UserRecord) -> AuthResult:
        token = new_session_token()
        session = AuthSessionRecord(
            user_id=user.id, token_hash=hash_token(token), expires_at=utcnow() + SESSION_LIFETIME
        )
        self._db.add(session)
        self._db.commit()
        return AuthResult(token=token, expires_at=session.expires_at, user=self.me(user))

    def authenticate(self, token: str) -> tuple[UserRecord, AuthSessionRecord] | None:
        found = self._users.session_by_hash(hash_token(token))
        if found is None:
            return None
        session, user = found
        now = utcnow()
        if as_utc(session.expires_at) <= now:
            self._db.delete(session)
            self._db.commit()
            return None
        if now - as_utc(session.last_used_at) > SESSION_REFRESH:
            session.last_used_at = now
            session.expires_at = now + SESSION_LIFETIME
            self._db.commit()
        return user, session

    def logout(self, session: AuthSessionRecord) -> None:
        self._db.delete(session)  # its device tokens go with it
        self._db.commit()

    def change_password(self, user: UserRecord, session: AuthSessionRecord, current: str, new: str) -> None:
        self.require_password(user, current)
        user.password_hash = hash_password(new)
        self._users.delete_sessions(user.id, keep=session.id)
        self._db.commit()

    def require_password(self, user: UserRecord, password: str) -> None:
        if not verify_password(password, user.password_hash):
            raise ApiError(403, "wrong_password", "The password is wrong.")

    def anonymise(self, user: UserRecord) -> None:
        """Erases the personal data and signs every phone out (the caller
        commits). The row stays, without a name, because the other people keep
        their conversations, sales and reviews."""
        if user.avatar_url:
            self._uploads.release([user.avatar_url])
        user.email = None
        user.username = f"deleted.{user.id}"
        user.display_name = DELETED_NAME
        user.password_hash = "deleted"
        user.bio = ""
        user.avatar_url = None
        user.deleted_at = utcnow()
        self._users.delete_sessions(user.id)

    def _free_username(self, display_name: str) -> str:
        ascii_name = unicodedata.normalize("NFKD", display_name).encode("ascii", "ignore").decode().lower()
        base = re.sub(r"[^a-z0-9]+", ".", ascii_name).strip(".")[:16].strip(".")
        if len(base) < 3:
            base = "member"
        if not self._users.username_taken(base):
            return base
        while True:
            candidate = f"{base}.{secrets.randbelow(100_000):05d}"
            if not self._users.username_taken(candidate):
                return candidate

    # ---- Profiles ----
    def update_profile(self, user: UserRecord, data: ProfileUpdate) -> Me:
        changes = data.model_dump(exclude_unset=True, exclude_none=True)
        username = changes.get("username")
        if username and username != user.username and self._users.username_taken(username):
            raise conflict("username_taken", "This username is already taken.")
        if "avatar_url" in changes:
            avatar = changes["avatar_url"] or None
            if avatar != user.avatar_url:
                if avatar:
                    self._uploads.claim([avatar], user.id)
                if user.avatar_url:
                    self._uploads.release([user.avatar_url])
            changes["avatar_url"] = avatar
        for name, value in changes.items():
            setattr(user, name, value)
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()
            raise conflict("username_taken", "This username is already taken.") from None
        return self.me(user)

    def public_users(self, user_ids: Iterable[int]) -> dict[int, PublicUser]:
        """Public cards of several people with a fixed number of queries, however many."""
        ids = {i for i in user_ids if i is not None}
        if not ids:
            return {}
        users = self._users.by_ids(ids)
        ratings = self._users.rating_counts(ids)
        handovers = self._users.handover_counts(ids)
        return {u.id: PublicUser(**_public(u, ratings.get(u.id, {}), handovers.get(u.id, 0))) for u in users}

    def profile(self, user_id: int) -> PublicProfile:
        user = self._users.by_id(user_id)
        if user is None:
            raise not_found("User")
        return PublicProfile(**self._profile_fields(user))

    def me(self, user: UserRecord) -> Me:
        return Me(
            **self._profile_fields(user),
            email=user.email or "",
            language=user.language,
            contact_policy=user.contact_policy,
            muted_channels=user.muted_channels,
            quiet_hours=user.quiet_hours,
        )

    def _profile_fields(self, user: UserRecord) -> dict:
        counts = self._users.rating_counts([user.id]).get(user.id, {})
        handovers = self._users.handover_counts([user.id]).get(user.id, 0)
        return {
            **_public(user, counts, handovers),
            "rating_counts": {n: counts.get(n, 0) for n in range(1, 6)},
            "active_listing_count": self._users.listing_count(user.id, ("active", "reserved")),
            "sold_count": self._users.listing_count(user.id, ("sold",)),
        }

    # ---- Blocks ----
    def block(self, user: UserRecord, other_id: int) -> None:
        if other_id == user.id:
            raise invalid("cannot_block_yourself", "You cannot block yourself.")
        if self._users.by_id(other_id, include_deleted=True) is None:
            raise not_found("User")
        if self._db.get(BlockRecord, (user.id, other_id)) is None:
            self._db.add(BlockRecord(blocker_id=user.id, blocked_id=other_id))
            try:
                self._db.commit()
            except IntegrityError:
                self._db.rollback()  # already blocked by a parallel request

    def unblock(self, user: UserRecord, other_id: int) -> None:
        row = self._db.get(BlockRecord, (user.id, other_id))
        if row is not None:
            self._db.delete(row)
            self._db.commit()

    def blocked(self, user: UserRecord) -> list[PublicUser]:
        ids = self._users.blocked_by(user.id)
        people = self.public_users(ids)
        return [people[i] for i in ids]


def _public(user: UserRecord, rating_counts: dict[int, int], handovers: int) -> dict:
    total = sum(rating_counts.values())
    return {
        "id": user.id,
        "username": user.username,
        "display_name": user.display_name,
        "avatar_url": user.avatar_url,
        "wilaya_id": user.wilaya_id,
        "bio": user.bio,
        "member_since": user.created_at,
        "rating": round(sum(r * n for r, n in rating_counts.items()) / total, 2) if total else None,
        "review_count": total,
        "handover_count": handovers,
    }
