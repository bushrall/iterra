"""Schemas of accounts and profiles.

PublicUser is what everyone sees. It must never gain an email, a phone number
or a session detail; those belong to Me, returned only to the account's owner.
"""

import re
from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, Field, field_validator

from app.core.reference import CATEGORY_IDS, WILAYA_IDS
from app.schemas.common import RequestModel, UtcDateTime

_EMAIL = re.compile(r"^[^@\s]{1,64}@[^@\s]+\.[^@\s]{2,}$")
_USERNAME = re.compile(r"^[a-z0-9](?:[a-z0-9._]{1,22})[a-z0-9]$")

Language = Literal["en", "fr", "ar"]
PushChannel = Literal[
    "messages", "offers", "requests", "reservations", "handovers", "priceDrops", "account"
]


def _email(v: str) -> str:
    v = v.lower()
    if not _EMAIL.fullmatch(v):
        raise ValueError("not a valid email address")
    return v


def _username(v: str) -> str:
    v = v.lower()
    if not _USERNAME.fullmatch(v):
        raise ValueError("use 3 to 24 letters, digits, dots or underscores")
    return v


def _wilaya(v: str) -> str:
    if v not in WILAYA_IDS:
        raise ValueError(f"unknown wilaya '{v}'")
    return v


Email = Annotated[str, Field(max_length=254), AfterValidator(_email)]
Username = Annotated[str, AfterValidator(_username)]
Wilaya = Annotated[str, AfterValidator(_wilaya)]
DisplayName = Annotated[str, Field(min_length=2, max_length=60)]


class _PasswordRequest(RequestModel):
    # Passwords are taken exactly as typed: no trimming.
    model_config = {"extra": "forbid", "str_strip_whitespace": False}


class RegisterRequest(_PasswordRequest):
    email: Email
    password: str = Field(min_length=8, max_length=128, repr=False)
    display_name: DisplayName
    username: Username | None = None
    wilaya_id: Wilaya = "alger"
    language: Language = "en"

    @field_validator("email", "display_name", mode="before")
    @classmethod
    def _trim(cls, v):
        return v.strip() if isinstance(v, str) else v


class LoginRequest(_PasswordRequest):
    email: str = Field(max_length=254)
    password: str = Field(max_length=128, repr=False)


class SuspensionAppeal(_PasswordRequest):
    """Proof of who is asking (password, or a Google ID token) and why."""

    email: str = Field(default="", max_length=254)
    password: str = Field(default="", max_length=128, repr=False)
    google_id_token: str | None = Field(default=None, max_length=4096, repr=False)
    message: str = Field(min_length=10, max_length=1000)


class GoogleLogin(_PasswordRequest):
    id_token: str = Field(min_length=20, max_length=4096, repr=False)
    # Only to link an existing account, after `link_required`.
    password: str | None = Field(default=None, max_length=128, repr=False)
    wilaya_id: Wilaya = "alger"
    language: Language = "en"


class GoogleLink(_PasswordRequest):
    id_token: str = Field(min_length=20, max_length=4096, repr=False)


class EmailCode(RequestModel):
    code: str = Field(pattern=r"^[0-9]{6}$", repr=False)


class EmailCorrection(_PasswordRequest):
    email: Email
    password: str = Field(max_length=128, repr=False)


class PasswordForgotten(RequestModel):
    email: Email


class PasswordReset(_PasswordRequest):
    email: Email
    code: str = Field(pattern=r"^[0-9]{6}$", repr=False)
    new_password: str = Field(min_length=8, max_length=128, repr=False)


class AuthOptions(BaseModel):
    """What this server can do, so that the app only offers what works."""

    email_codes: bool = Field(description="Verification and password reset by email are available.")
    google_client_id: str | None = Field(description="The `serverClientId` of Google sign-in; null when it is off.")


class PasswordChange(_PasswordRequest):
    """The current password, or a fresh Google ID token for an account that
    never had one."""

    current_password: str = Field(default="", max_length=128, repr=False)
    google_id_token: str | None = Field(default=None, max_length=4096, repr=False)
    new_password: str = Field(min_length=8, max_length=128, repr=False)


class AccountDeletion(_PasswordRequest):
    password: str = Field(default="", max_length=128, repr=False)
    google_id_token: str | None = Field(default=None, max_length=4096, repr=False)


class Interests(RequestModel):
    """What somebody said they look for, when they started."""

    categories: list[str] = Field(default_factory=list, max_length=len(CATEGORY_IDS))
    min_price: int | None = Field(default=None, ge=0, le=100_000_000)
    max_price: int | None = Field(default=None, ge=0, le=100_000_000)

    @field_validator("categories")
    @classmethod
    def _known(cls, v: list[str]) -> list[str]:
        if any(c not in CATEGORY_IDS for c in v):
            raise ValueError("unknown category")
        return list(dict.fromkeys(v))


class ProfileUpdate(RequestModel):
    """Only the fields that are sent change."""

    display_name: DisplayName | None = None
    username: Username | None = None
    wilaya_id: Wilaya | None = None
    bio: str | None = Field(default=None, max_length=300)
    # A photo from POST /uploads/images; an empty text removes the photo.
    avatar_url: str | None = Field(default=None, max_length=500)
    language: Language | None = None
    contact_policy: Literal["anyone", "verifiedOnly"] | None = None
    muted_channels: list[PushChannel] | None = None
    quiet_hours: bool | None = None
    interests: Interests | None = None


class PublicUser(BaseModel):
    id: int
    username: str
    display_name: str
    avatar_url: str | None
    wilaya_id: str
    bio: str
    member_since: UtcDateTime
    rating: float | None = Field(description="Average of the verified reviews; null without any.")
    review_count: int
    handover_count: int = Field(description="Completed handovers, bought and sold.")


class PublicProfile(PublicUser):
    rating_counts: dict[int, int] = Field(description="Number of reviews for each rating from 1 to 5.")
    active_listing_count: int
    sold_count: int


class Me(PublicProfile):
    email: str
    language: Language
    contact_policy: str
    muted_channels: list[str]
    quiet_hours: bool
    email_verified: bool = False
    must_verify_email: bool = Field(default=False, description="True: publishing, writing and reserving wait for it.")
    has_password: bool = True
    google_linked: bool = False
    restricted_until: UtcDateTime | None = None
    is_moderator: bool = False
    role: Literal["user", "moderator", "owner"] = "user"
    interests: Interests | None = None


class AuthResult(BaseModel):
    token: str = Field(description="Send it as `Authorization: Bearer <token>`. Shown only once.")
    expires_at: UtcDateTime
    user: Me
    created: bool = Field(default=False, description="Google sign-in only: this call created the account.")
