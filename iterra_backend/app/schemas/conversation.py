"""Schemas of the chat. Everything here is private to the two participants."""

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.schemas.common import RequestModel, UtcDateTime
from app.schemas.deal import ClientId, HandoverState, MeetingRead, OfferRead, ReservationSummary
from app.schemas.listing import ListingRead
from app.schemas.user import PublicUser


class ConversationCreate(RequestModel):
    listing_id: int


class MessageCreate(RequestModel):
    """A text or a photo (uploaded first through /uploads/images)."""

    text: str = Field(default="", max_length=2000)
    image_url: str | None = Field(default=None, max_length=500)
    client_id: str | None = ClientId

    @model_validator(mode="after")
    def _one_content(self) -> "MessageCreate":
        if bool(self.text) == bool(self.image_url):
            raise ValueError("send either a text or a photo")
        return self


class MessageEdit(RequestModel):
    text: str = Field(min_length=1, max_length=2000)


class InboxState(RequestModel):
    """Only the fields that are sent change. Nobody else sees them."""

    pinned: bool | None = None
    flagged: bool | None = None


class ReadUpTo(RequestModel):
    message_id: int = Field(ge=1)


class MessageRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    sender_id: int | None
    kind: str = Field(description="text, photo, offer, reservation, meeting or event")
    body: str
    image_url: str | None
    event: str | None
    offer_id: int | None
    reservation_id: int | None
    meeting_id: int | None
    client_id: str | None
    created_at: UtcDateTime
    edited_at: UtcDateTime | None = None
    deleted_at: UtcDateTime | None = Field(
        default=None, description="Deleted for everyone: `body` then holds a notice in the reader's language."
    )
    editable_until: UtcDateTime | None = Field(
        default=None, description="Only on the caller's own texts: until when they can be edited. Null: not editable."
    )
    deletable_until: UtcDateTime | None = Field(
        default=None, description="Same, for deleting the message for everyone."
    )


class ConversationRead(BaseModel):
    """A conversation with the current state of its deal."""

    id: int
    listing: ListingRead
    buyer_id: int
    seller_id: int
    other: PublicUser
    unread_count: int
    other_read_id: int = Field(description="Id of the last message the other person has read.")
    last_message: MessageRead | None
    updated_at: UtcDateTime
    blocked_by_me: bool
    offers: list[OfferRead]
    reservations: list[ReservationSummary]
    meetings: list[MeetingRead]
    agreed_price: int | None = Field(description="Price of one unit agreed for the next reservation, or for the running one.")
    handover: HandoverState | None
    completed_handover_id: int | None = Field(description="Of the latest reservation, once it is completed.")
    reviewed_by_me: bool
    pinned: bool = False
    flagged: bool = False
    revision: int = Field(default=0, description="Grows with every edited or deleted message.")


class ConversationSnapshot(BaseModel):
    """What every chat action returns, so both phones show the same state."""

    conversation: ConversationRead
    messages: list[MessageRead]
    has_older: bool = False
    changed: list[MessageRead] = Field(
        default_factory=list, description="With `after_revision`: messages edited or deleted since then."
    )
