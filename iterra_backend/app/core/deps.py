"""Dependencies shared by the routers: who is calling, and with what settings."""

from functools import lru_cache
from typing import Annotated

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.config import Settings, get_settings
from app.core.errors import ApiError
from app.core.rate_limit import RateLimiter
from app.database import get_db
from app.models.user import AuthSessionRecord, UserRecord
from app.services.user_service import UserService

DbDep = Annotated[Session, Depends(get_db)]
SettingsDep = Annotated[Settings, Depends(get_settings)]

_bearer = HTTPBearer(auto_error=False, description="The token returned by /auth/login or /auth/register.")


def get_user_service(db: DbDep, settings: SettingsDep) -> UserService:
    return UserService(db, image_url_prefix=settings.cloudinary_url_prefix)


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
