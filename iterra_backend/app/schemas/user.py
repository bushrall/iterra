"""Schemas of accounts and profiles.

PublicUser is what everyone sees. It must never gain an email, a phone number
or a session detail; those belong to Me, returned only to the account's owner.
"""

import re
from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, Field, field_validator

from app.core.reference import WILAYA_IDS
from app.schemas.common import RequestModel, UtcDateTime

_EMAIL = re.compile(r"^[^@\s]{1,64}@[^@\s]+\.[^@\s]{2,}$")
_USERNAME = re.compile(r"^[a-z0-9](?:[a-z0-9._]{1,22})[a-z0-9]$")

Language = Literal["en", "fr", "ar"]
PushChannel = Literal["messages", "offers", "reservations", "handovers", "priceDrops"]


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


class PasswordChange(_PasswordRequest):
    current_password: str = Field(max_length=128, repr=False)
    new_password: str = Field(min_length=8, max_length=128, repr=False)


class AccountDeletion(_PasswordRequest):
    password: str = Field(max_length=128, repr=False)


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


class AuthResult(BaseModel):
    token: str = Field(description="Send it as `Authorization: Bearer <token>`. Shown only once.")
    expires_at: UtcDateTime
    user: Me
