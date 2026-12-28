"""Schemas of the activity, the recommendations and the similar items."""

from typing import Literal

from pydantic import BaseModel, Field, model_validator

from app.core.reference import CATEGORY_IDS, WILAYA_IDS
from app.schemas.common import RequestModel
from app.schemas.listing import ListingRead

Tier = Literal["very_close", "strong", "related", "broader"]
Reason = Literal[
    "liked", "saved", "purchased", "viewed", "searched", "section", "similar_people", "interests", "wilaya",
    "popular", "new", "discovery",
]  # fmt: skip


class ListingActivity(RequestModel):
    """What happened to one listing on this phone since the last call."""

    listing_id: int
    shown: int = Field(default=0, ge=0, le=100, description="Times it was seen in a list.")
    opened: int = Field(default=0, ge=0, le=100)
    seconds: int = Field(default=0, ge=0, le=3600, description="Time spent on its page.")


class SearchActivity(RequestModel):
    text: str = Field(default="", max_length=100)
    category_id: str | None = None
    section: str | None = Field(default=None, max_length=120)
    wilaya_ids: list[str] = Field(default_factory=list, max_length=58)
    min_price: int | None = Field(default=None, ge=0, le=100_000_000)
    max_price: int | None = Field(default=None, ge=0, le=100_000_000)

    @model_validator(mode="after")
    def _known(self) -> "SearchActivity":
        if self.category_id is not None and self.category_id not in CATEGORY_IDS:
            raise ValueError("unknown category")
        if any(w not in WILAYA_IDS for w in self.wilaya_ids):
            raise ValueError("unknown wilaya")
        return self


class Activity(RequestModel):
    listings: list[ListingActivity] = Field(default_factory=list, max_length=100)
    searches: list[SearchActivity] = Field(default_factory=list, max_length=20)


class Feedback(RequestModel):
    kind: Literal["not_interested", "more", "less"]


class Recommendation(BaseModel):
    listing: ListingRead
    reason: Reason = Field(description="The main reason. It never says anything about another person.")


class RecommendationPage(BaseModel):
    items: list[Recommendation]
    next_cursor: str | None = Field(description="Send it back for the next page; null at the end.")
    personal: bool = Field(description="False while too little is known about this person.")


class SimilarItem(BaseModel):
    listing: ListingRead
    tier: Tier
    score: float


class SimilarPage(BaseModel):
    items: list[SimilarItem] = Field(description="Closest first.")
    total: int
    has_size: bool = Field(description="The item has a size: `same_size` can be asked for.")
