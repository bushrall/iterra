"""Schemas of offers, reservations, meetings, handovers and reviews."""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.schemas.common import RequestModel, UtcDateTime
from app.schemas.listing import ListingRead
from app.schemas.user import PublicUser

ClientId = Field(
    default=None,
    pattern=r"^[A-Za-z0-9_-]{8,64}$",
    description="Chosen by the app. Sending the same id again does not repeat the action.",
)


class OfferCreate(RequestModel):
    amount: int = Field(gt=0, le=100_000_000, description="Whole Algerian dinars (DZD).")
    client_id: str | None = ClientId


class MeetingCreate(RequestModel):
    place: str = Field(min_length=2, max_length=120)
    starts_at: datetime

    @field_validator("starts_at")
    @classmethod
    def _with_time_zone(cls, v: datetime) -> datetime:
        if v.tzinfo is None:
            raise ValueError("send the time with its time zone")
        return v


class HandoverConfirm(RequestModel):
    code: str = Field(pattern=r"^[0-9]{6}$", repr=False)


class ReviewCreate(RequestModel):
    rating: int = Field(ge=1, le=5)
    comment: str = Field(default="", max_length=280)


class _Record(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class OfferRead(_Record):
    id: int
    conversation_id: int
    sender_id: int
    amount: int
    status: Literal["pending", "accepted", "declined", "withdrawn", "countered", "expired"]
    counter_to_id: int | None
    created_at: UtcDateTime
    expires_at: UtcDateTime
    closed_at: UtcDateTime | None


class MeetingRead(_Record):
    """Sent only to the two people of the conversation."""

    id: int
    reservation_id: int
    proposer_id: int
    place: str
    starts_at: UtcDateTime
    status: Literal["pending", "agreed", "declined", "replaced", "cancelled"]


class ReservationSummary(_Record):
    id: int
    conversation_id: int
    listing_id: int
    buyer_id: int
    price: int
    status: Literal["active", "completed", "cancelled", "expired"]
    created_at: UtcDateTime
    expires_at: UtcDateTime
    closed_at: UtcDateTime | None


class ReservationRead(ReservationSummary):
    listing: ListingRead
    meeting: MeetingRead | None = Field(description="The agreed meeting, if any.")


class HandoverCode(BaseModel):
    code: str = Field(description="Six digits, returned only here and only to the person who asked.")
    expires_at: UtcDateTime
    attempts: int


class HandoverState(BaseModel):
    """Progress of the handover, without the code."""

    issued_by_id: int
    code_expires_at: UtcDateTime | None
    attempts_left: int


class HandoverRead(BaseModel):
    """A completed sale."""

    id: int
    conversation_id: int
    listing: ListingRead
    buyer: PublicUser
    seller: PublicUser
    price: int
    completed_at: UtcDateTime
    reviewed_by_me: bool


class ReviewRead(BaseModel):
    id: int
    handover_id: int
    author: PublicUser
    subject_id: int
    rating: int
    comment: str
    item_title: str
    created_at: UtcDateTime
