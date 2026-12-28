"""ORM models of the chat: conversations and their messages."""

from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Index, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class ConversationRecord(Base):
    """The private thread between one buyer and the owner of one listing."""

    __tablename__ = "conversations"
    __table_args__ = (
        UniqueConstraint("listing_id", "buyer_id", name="uq_conversations_listing_buyer"),
        CheckConstraint("buyer_id <> seller_id", name="ck_conversations_two_people"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id"), nullable=False)
    buyer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    seller_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    # Id of the last message each person has read.
    buyer_read_id: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    seller_read_id: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    # Grows with every edited or deleted message, so that a phone can ask for
    # "what changed since revision N" (new messages are found by their id).
    revision: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow, index=True)

    def other(self, user_id: int) -> int:
        return self.seller_id if user_id == self.buyer_id else self.buyer_id


class MessageRecord(Base):
    """One entry of the thread: text, photo, a document of the deal (offer,
    reservation, meeting) or an event such as "offer_accepted"."""

    __tablename__ = "messages"
    __table_args__ = (
        # Sending the same message twice (retry after a lost answer) stores it once.
        UniqueConstraint("conversation_id", "sender_id", "client_id", name="uq_messages_client_id"),
        Index("ix_messages_conversation_id_id", "conversation_id", "id"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False)
    # Null for events nobody caused, such as an expiry.
    sender_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    kind: Mapped[str] = mapped_column(String(16), nullable=False)
    body: Mapped[str] = mapped_column(Text, nullable=False, default="")
    image_url: Mapped[str | None] = mapped_column(String(500))
    event: Mapped[str | None] = mapped_column(String(32))
    offer_id: Mapped[int | None] = mapped_column(ForeignKey("offers.id"))
    reservation_id: Mapped[int | None] = mapped_column(ForeignKey("reservations.id"))
    meeting_id: Mapped[int | None] = mapped_column(ForeignKey("meetings.id"))
    client_id: Mapped[str | None] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    edited_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # Deleted for everyone: the text and the photo are erased, the row stays.
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # Conversation revision of the last edit or deletion; 0: never changed.
    revision: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")


class HiddenMessageRecord(Base):
    """A message one person deleted for themselves only."""

    __tablename__ = "hidden_messages"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    message_id: Mapped[int] = mapped_column(ForeignKey("messages.id", ondelete="CASCADE"), primary_key=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class ConversationStateRecord(Base):
    """How one person keeps a conversation in their own inbox. No row: as usual."""

    __tablename__ = "conversation_states"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    conversation_id: Mapped[int] = mapped_column(
        ForeignKey("conversations.id", ondelete="CASCADE"), primary_key=True, index=True
    )
    pinned_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    flagged_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # The person deleted the conversation up to this message: they never see
    # those again, and the conversation comes back only with a newer one.
    cleared_id: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
