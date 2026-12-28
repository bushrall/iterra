"""Schemas of drafts. A draft is unfinished: nothing in it is required, and
the rules of a listing are checked only when it is published."""

from datetime import datetime, timedelta

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.clock import utcnow
from app.core.reference import CATEGORY_IDS, MAX_PHOTOS, MAX_VARIANTS, WILAYA_IDS, ItemCondition
from app.schemas.common import RequestModel, UtcDateTime
from app.schemas.listing import LocalizedText


class DraftVariant(RequestModel):
    size: LocalizedText | None = None
    color: LocalizedText | None = None
    quantity: int = Field(default=1, ge=0, le=999)


class DraftPhoto(RequestModel):
    """A photo stays on the phone until the listing is published. Only one that
    was already uploaded (a publication that failed half-way) has a `url`."""

    id: str = Field(max_length=64)
    url: str = Field(max_length=500, pattern=r"^https://\S+$")
    public_id: str | None = Field(default=None, max_length=255)
    size_bytes: int = Field(default=0, ge=0)


class DraftContent(RequestModel):
    category_id: str
    title: str = Field(default="", max_length=80)
    description: str = Field(default="", max_length=2000)
    price: int | None = Field(default=None, ge=0, le=100_000_000)
    condition: ItemCondition | None = None
    wilaya_id: str | None = None
    open_to_offers: bool = True
    quantity: int = Field(default=1, ge=1, le=999)
    variants: list[DraftVariant] = Field(default_factory=list, max_length=MAX_VARIANTS)
    # The answers of the form, by the app's own keys ("section", "size"...).
    fields: dict[str, str] = Field(default_factory=dict, max_length=30)
    photo_count: int = Field(default=0, ge=0, le=MAX_PHOTOS)
    photos: list[DraftPhoto] = Field(default_factory=list, max_length=MAX_PHOTOS)
    # So that publishing it again after a lost answer creates one listing.
    publish_key: str | None = Field(default=None, pattern=r"^[A-Za-z0-9_-]{8,64}$")
    upload_failed: bool = False

    @field_validator("category_id")
    @classmethod
    def _category(cls, v: str) -> str:
        if v not in CATEGORY_IDS:
            raise ValueError("unknown category")
        return v

    @field_validator("wilaya_id")
    @classmethod
    def _wilaya(cls, v: str | None) -> str | None:
        if v is not None and v not in WILAYA_IDS:
            raise ValueError("unknown wilaya")
        return v

    @field_validator("fields")
    @classmethod
    def _short(cls, v: dict[str, str]) -> dict[str, str]:
        if any(len(k) > 40 or len(x) > 200 for k, x in v.items()):
            raise ValueError("a field is too long")
        return v


class DraftWrite(RequestModel):
    edited_at: datetime
    content: DraftContent

    @field_validator("edited_at")
    @classmethod
    def _time(cls, v: datetime) -> datetime:
        if v.tzinfo is None:
            raise ValueError("send the time with its time zone")
        # A phone whose clock is ahead must not win for ever.
        return min(v, utcnow() + timedelta(minutes=5))


class DraftRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    content: DraftContent
    created_at: UtcDateTime
    edited_at: UtcDateTime
