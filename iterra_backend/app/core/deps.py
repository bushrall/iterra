"""Dependencies shared by the routers: who is calling, and with what settings."""

from functools import lru_cache
from typing import Annotated

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.clock import iso
from app.core.config import Settings, get_settings
from app.core.errors import ApiError
from app.core.rate_limit import RateLimiter
from app.database import get_db
from app.models.user import AuthSessionRecord, UserRecord
from app.repositories.user_repository import UserRepository
from app.services.user_service import UserService

DbDep = Annotated[Session, Depends(get_db)]
SettingsDep = Annotated[Settings, Depends(get_settings)]

_bearer = HTTPBearer(auto_error=False, description="The token returned by /auth/login or /auth/register.")


def get_user_service(db: DbDep, settings: SettingsDep) -> UserService:
    return UserService(
        db,
        image_url_prefix=settings.cloudinary_url_prefix,
        moderator_emails=settings.moderator_email_list,
        owner_email=settings.owner_address,
    )


UserServiceDep = Annotated[UserService, Depends(get_user_service)]


class Caller:
    """The signed-in person and the session of the phone they use."""

    def __init__(self, user: UserRecord, session: AuthSessionRecord) -> None:
        self.user = user
        self.session = session

    @property
    def id(self) -> int:
        return self.user.id


def get_caller(
    users: UserServiceDep, credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)]
) -> Caller:
    if credentials is None:
        raise ApiError(401, "not_signed_in", "Sign in to do this.")
    found = users.authenticate(credentials.credentials)
    if found is None:
        raise ApiError(401, "session_expired", "This session has ended. Sign in again.")
    return Caller(*found)


CallerDep = Annotated[Caller, Depends(get_caller)]


def get_member(caller: CallerDep) -> Caller:
    """A caller who may publish, write and deal: the address is verified (for
    the accounts that must) and no moderator limited the account."""
    if caller.user.must_verify_email and caller.user.email_verified_at is None:
        raise ApiError(403, "email_not_verified", "Verify your email address first.")
    if caller.user.is_restricted():
        assert caller.user.restricted_until is not None
        until = iso(caller.user.restricted_until)
        raise ApiError(403, "account_restricted", "This account is limited for now.", extra={"until": until})
    return caller


MemberDep = Annotated[Caller, Depends(get_member)]


def get_moderator(caller: CallerDep, users: UserServiceDep) -> Caller:
    if not users.is_moderator(caller.user):
        raise ApiError(404, "not_found", "Not found.")
    return caller


def get_owner(caller: CallerDep, users: UserServiceDep) -> Caller:
    if users.role(caller.user) != "owner":
        raise ApiError(404, "not_found", "Not found.")
    return caller


def get_viewer_id(
    users: UserServiceDep, credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)]
) -> int | None:
    """Who is looking at a public page, if signed in: people who blocked each
    other must not see each other there. An ended session browses like anyone."""
    found = users.authenticate(credentials.credentials) if credentials else None
    return found[0].id if found else None


def get_owner_account(settings: SettingsDep, db: DbDep) -> UserRecord | None:
    """The owner's account, once its address is verified."""
    email = settings.owner_address
    user = UserRepository(db).by_email(email) if email else None
    return user if user is not None and user.email_verified_at is not None else None


ViewerDep = Annotated[int | None, Depends(get_viewer_id)]


@lru_cache
def _auth_limiter(limit: int, window: int) -> RateLimiter:
    return RateLimiter(limit, window)


def limit_auth_requests(request: Request, settings: SettingsDep) -> None:
    """Slows down automated registrations and password guessing by address.
    Each account is also locked after repeated failures (see UserService)."""
    limiter = _auth_limiter(settings.auth_rate_limit, settings.auth_rate_window_seconds)
    client = request.client.host if request.client else "unknown"
    if not limiter.try_acquire(client):
        raise ApiError(429, "too_many_attempts", "Too many attempts. Try again later.")
