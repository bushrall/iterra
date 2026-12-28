"""ORM models of a sale: offers, reservations, meetings, handovers, reviews.

The partial unique indexes are the last line of defence against two requests
arriving together: whatever the code does, the database refuses a second
active reservation or a second pending offer in a conversation. The stock of
an item is protected by the lock on its listing (see StockService).
"""

from datetime import datetime

from sqlalchemy import (
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    UniqueConstraint,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.clock import utcnow
from app.database import Base
from app.models.variant import VariantRecord

_PENDING = text("status = 'pending'")
_ACTIVE = text("status = 'active'")


class OfferRecord(Base):
    __tablename__ = "offers"
    __table_args__ = (
        CheckConstraint("amount > 0", name="ck_offers_amount_positive"),
        Index(
            "uq_offers_one_pending",
            "conversation_id",
            unique=True,
            sqlite_where=_PENDING,
            postgresql_where=_PENDING,
        ),
        UniqueConstraint("conversation_id", "sender_id", "client_id", name="uq_offers_client_id"),
        Index("ix_offers_status_expires_at", "status", "expires_at"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    conversation_id: Mapped[int] = mapped_column(
        ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False, index=True
    )
    sender_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False)
    amount: Mapped[int] = mapped_column(Integer, nullable=False)  # whole DZD
    # pending, accepted, declined, withdrawn, countered, expired
    status: Mapped[str] = mapped_column(String(16), nullable=False, default="pending")
    # The offer this one answers, when it is a counteroffer.
    counter_to_id: Mapped[int | None] = mapped_column(ForeignKey("offers.id"))
    client_id: Mapped[str | None] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class ReservationRecord(Base):
    __tablename__ = "reservations"
    __table_args__ = (
        CheckConstraint("price > 0", name="ck_reservations_price_positive"),
        CheckConstraint("quantity >= 1", name="ck_reservations_quantity"),
        Index(
            "uq_reservations_active_per_conversation",
            "conversation_id",
            unique=True,
            sqlite_where=_ACTIVE,
            postgresql_where=_ACTIVE,
        ),
        Index(
            "uq_reservations_one_pending",
            "conversation_id",
            unique=True,
            sqlite_where=_PENDING,
            postgresql_where=_PENDING,
        ),
        Index("ix_reservations_status_expires_at", "status", "expires_at"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    conversation_id: Mapped[int] = mapped_column(ForeignKey("conversations.id"), nullable=False, index=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id"), nullable=False, index=True)
    buyer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    # The size and color asked for, when the listing offers a choice.
    variant_id: Mapped[int | None] = mapped_column(
        ForeignKey("listing_variants.id", name="fk_reservations_variant_id")
    )
    # Units asked for. They are held only while the reservation is active.
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=1, server_default="1")
    price: Mapped[int] = mapped_column(Integer, nullable=False)  # agreed price of all the units, whole DZD
    # pending: asked, the seller has not answered. active: confirmed by the
    # seller, the units are held. rejected, cancelled, expired, completed: over.
    status: Mapped[str] = mapped_column(String(16), nullable=False, default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    # Pending: the seller's time to answer. Active: the end of the hold.
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # When the seller answered.
    answered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    cancelled_by_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    variant: Mapped[VariantRecord | None] = relationship(viewonly=True, lazy="selectin")


class MeetingRecord(Base):
    """Where and when to meet. Visible to the two people only."""

    __tablename__ = "meetings"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    reservation_id: Mapped[int] = mapped_column(
        ForeignKey("reservations.id", ondelete="CASCADE"), nullable=False, index=True
    )
    proposer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False)
    place: Mapped[str] = mapped_column(String(120), nullable=False)
    starts_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # pending, agreed, declined, replaced, cancelled
    status: Mapped[str] = mapped_column(String(16), nullable=False, default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class HandoverRecord(Base):
    """The one-time code of a reservation and, once confirmed, the permanent
    record of the sale."""

    __tablename__ = "handovers"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    reservation_id: Mapped[int] = mapped_column(ForeignKey("reservations.id"), nullable=False, unique=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id"), nullable=False)
    buyer_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    seller_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    price: Mapped[int] = mapped_column(Integer, nullable=False)
    # Who shows the code; only the other person can confirm it.
    issued_by_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False)
    code_hash: Mapped[str | None] = mapped_column(String(64))
    code_salt: Mapped[str | None] = mapped_column(String(32))
    code_expires_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    attempts_left: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class ReviewRecord(Base):
    """A review left by one participant about the other, after a completed handover."""

    __tablename__ = "reviews"
    __table_args__ = (
        UniqueConstraint("handover_id", "author_id", name="uq_reviews_handover_author"),
        CheckConstraint("rating BETWEEN 1 AND 5", name="ck_reviews_rating"),
        CheckConstraint("author_id <> subject_id", name="ck_reviews_two_people"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    handover_id: Mapped[int] = mapped_column(ForeignKey("handovers.id"), nullable=False)
    author_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False)
    subject_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    rating: Mapped[int] = mapped_column(Integer, nullable=False)
    comment: Mapped[str] = mapped_column(Text, nullable=False, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
