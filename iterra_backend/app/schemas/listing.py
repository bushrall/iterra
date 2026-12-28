"""Request and response schemas of the listing endpoints."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.core.reference import CATEGORY_IDS, MAX_PHOTOS, MAX_UNITS, MAX_VARIANTS, WILAYA_IDS, ItemCondition, ListingStatus
from app.schemas.common import UtcDateTime
from app.schemas.user import PublicUser


class LocalizedText(BaseModel):
    """A text in the three app languages (same shape as LocalizedText in Flutter)."""

    model_config = ConfigDict(extra="forbid")

    en: str = Field(min_length=1, max_length=120)
    fr: str = Field(min_length=1, max_length=120)
    ar: str = Field(min_length=1, max_length=120)


class ListingAttribute(BaseModel):
    """One line of the specification table (size, brand, storage...)."""

    model_config = ConfigDict(extra="forbid")

    label: LocalizedText
    value: LocalizedText


Availability = Literal["available", "few_left", "last_item", "reserved", "sold_out", "removed"]


class VariantCreate(BaseModel):
    """One combination of size and color, with its own units."""

    model_config = ConfigDict(extra="forbid")

    size: LocalizedText | None = None
    color: LocalizedText | None = None
    # Zero: a combination that exists but is not in stock.
    quantity: int = Field(ge=0, le=MAX_UNITS, strict=True)

    @model_validator(mode="after")
    def _is_a_choice(self) -> "VariantCreate":
        if self.size is None and self.color is None:
            raise ValueError("say which size or which color")
        if not all(self.key[i] for i, v in enumerate((self.size, self.color)) if v is not None):
            raise ValueError("a size or a color cannot be blank")
        return self

    @property
    def key(self) -> tuple[str, str]:
        return tuple(" ".join(v.en.split()).casefold() if v else "" for v in (self.size, self.color))  # type: ignore[return-value]


def _check_variants(v: list[VariantCreate]) -> list[VariantCreate]:
    if len({(x.size is None, x.color is None) for x in v}) > 1:
        raise ValueError("every variant needs the same choices: a size, a color or both")
    if len({x.key for x in v}) != len(v):
        raise ValueError("two variants are the same")
    if v and not any(x.quantity for x in v):
        raise ValueError("at least one variant must be in stock")
    return v


class VariantRead(BaseModel):
    id: int
    size: LocalizedText | None
    color: LocalizedText | None
    quantity: int
    available_quantity: int = Field(description="Units of this combination a buyer can still ask for.")
    reserved_quantity: int
    sold_quantity: int
    availability: Availability


def _check_wilaya(v: str) -> str:
    if v not in WILAYA_IDS:
        raise ValueError(f"unknown wilaya '{v}'")
    return v


def _check_images(v: list[str]) -> list[str]:
    if any(not ref.strip() or len(ref) > 500 for ref in v):
        raise ValueError("image references must be non-empty strings of at most 500 characters")
    # Only HTTPS URLs (what POST /uploads/images returns): no local
    # file paths, no plain http, no duplicates.
    if any(not ref.startswith("https://") or any(c.isspace() for c in ref) for ref in v):
        raise ValueError("image references must be https:// URLs")
    if len(set(v)) != len(v):
        raise ValueError("image references must be different")
    return v


class ListingCreate(BaseModel):
    """Body of POST /listings. The server sets id, status and created_at."""

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    title: str = Field(min_length=1, max_length=80)
    description: str = Field(default="", max_length=2000)
    price: int = Field(gt=0, le=100_000_000, description="Whole Algerian dinars (DZD).")
    category_id: str
    condition: ItemCondition
    wilaya_id: str
    # Sent by the Sprint 1 app. Accepted so that its requests stay valid, but
    # ignored: the seller is always the signed-in account.
    seller_id: str | None = Field(default=None, max_length=64, deprecated=True)
    open_to_offers: bool = True
    quantity: int = Field(default=1, ge=1, le=MAX_UNITS, strict=True, description="Identical units for sale.")
    variants: list[VariantCreate] = Field(
        default_factory=list,
        max_length=MAX_VARIANTS,
        description="Sizes and colors, each with its units. With some, `quantity` is ignored: it is their sum.",
    )
    photo_count: int = Field(default=1, ge=1, le=MAX_PHOTOS)
    image_refs: list[str] = Field(default_factory=list, max_length=MAX_PHOTOS)
    attributes: list[ListingAttribute] = Field(default_factory=list, max_length=12)

    @field_validator("category_id")
    @classmethod
    def _known_category(cls, v: str) -> str:
        if v not in CATEGORY_IDS:
            raise ValueError(f"unknown category '{v}'")
        return v

    _wilaya = field_validator("wilaya_id")(_check_wilaya)
    _images = field_validator("image_refs")(_check_images)
    _variants = field_validator("variants")(_check_variants)

    @model_validator(mode="after")
    def _count_matches_images(self) -> "ListingCreate":
        if self.image_refs and self.photo_count != len(self.image_refs):
            raise ValueError("photo_count must equal the number of image_refs")
        return self


class ListingUpdate(BaseModel):
    """Body of PATCH /listings/{id}: only the fields that are sent change.
    The category cannot change, because the attributes depend on it."""

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    title: str | None = Field(default=None, min_length=1, max_length=80)
    description: str | None = Field(default=None, max_length=2000)
    price: int | None = Field(default=None, gt=0, le=100_000_000)
    condition: ItemCondition | None = None
    wilaya_id: str | None = None
    open_to_offers: bool | None = None
    image_refs: list[str] | None = Field(default=None, min_length=1, max_length=MAX_PHOTOS)
    attributes: list[ListingAttribute] | None = Field(default=None, max_length=12)

    @field_validator("wilaya_id")
    @classmethod
    def _wilaya(cls, v: str | None) -> str | None:
        return v if v is None else _check_wilaya(v)

    @field_validator("image_refs")
    @classmethod
    def _images(cls, v: list[str] | None) -> list[str] | None:
        return v if v is None else _check_images(v)


class StockChange(BaseModel):
    """Body of PUT /listings/{id}/stock."""

    model_config = ConfigDict(extra="forbid")

    available: int = Field(
        ge=0, le=MAX_UNITS, strict=True, description="Units left for new buyers. Reserved and sold ones stay as they are."
    )
    expected: int = Field(
        ge=0, strict=True, description="The available units the seller was looking at. If they changed since: 409 stock_changed."
    )
    variant_id: int | None = Field(default=None, description="Which one, for a listing with sizes or colors.")


class StockMovement(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    variant_id: int | None
    kind: Literal["published", "adjusted", "reserved", "released", "sold"]
    units: int = Field(description="Negative only when the seller took units away.")
    available: int = Field(description="Left for new buyers after the change.")
    created_at: UtcDateTime


class ListingRead(BaseModel):
    """A listing as returned by the API."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    description: str
    price: int
    category_id: str
    section: str | None = Field(default=None, description="English name of the section, e.g. Laptops.")
    condition: ItemCondition
    wilaya_id: str
    seller_id: str
    open_to_offers: bool
    status: ListingStatus = Field(description="reserved: every unit left is held. sold: sold out.")
    initial_quantity: int = Field(description="Units offered when it was published.")
    quantity: int = Field(description="Units offered in all so far: available + reserved + sold.")
    available_quantity: int = Field(default=0, description="Units a buyer can still ask for.")
    reserved_quantity: int = Field(default=0, description="Units held by confirmed reservations.")
    sold_quantity: int = Field(default=0, description="Units handed over.")
    availability: Availability = "available"
    variants: list[VariantRead] = Field(
        default_factory=list, description="The sizes and colors to choose from. Empty: nothing to choose."
    )
    photo_count: int
    image_refs: list[str]
    attributes: list[ListingAttribute]
    created_at: UtcDateTime
    seller: PublicUser | None = Field(default=None, description="Public card of the seller.")
    favourite_count: int = Field(default=0, description="How many people saved this item.")


class StockRead(BaseModel):
    """The seller's view of the stock."""

    listing: ListingRead
    history: list[StockMovement] = Field(description="Newest first, at most 100.")


class ListingPage(BaseModel):
    """Body of GET /listings."""

    items: list[ListingRead]
    count: int = Field(description="Number of items in this response.")
    total: int = Field(description="Number of listings that match the filters.")
