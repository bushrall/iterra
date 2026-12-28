"""ORM models of what the recommendations are made from.

Saved items, reservations and purchases are not copied here: they are read
where they already are. Closing an account deletes these rows.
"""

from datetime import datetime

from sqlalchemy import JSON, Boolean, DateTime, Float, ForeignKey, Index, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class InterestRecord(Base):
    """What one person did with one listing, added up: one row, however many
    times they saw it, so the table stays small."""

    __tablename__ = "listing_interests"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id", ondelete="CASCADE"), primary_key=True, index=True)
    # Shown in a list.
    impressions: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    # Opened, and for how long in all.
    views: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    seconds: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    last_shown_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    last_viewed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class SearchRecord(Base):
    """A search or a category somebody looked through. Only the latest are kept."""

    __tablename__ = "searches"
    __table_args__ = (Index("ix_searches_user_id_id", "user_id", "id"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    text: Mapped[str] = mapped_column(String(100), nullable=False, default="")
    category_id: Mapped[str | None] = mapped_column(String(32))
    section: Mapped[str | None] = mapped_column(String(120))
    wilaya_ids: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    min_price: Mapped[int | None] = mapped_column(Integer)
    max_price: Mapped[int | None] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class FeedbackRecord(Base):
    """What somebody said about a recommendation."""

    __tablename__ = "recommendation_feedback"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id", ondelete="CASCADE"), primary_key=True)
    kind: Mapped[str] = mapped_column(String(16), nullable=False)  # not_interested, more, less
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class TasteRecord(Base):
    """The calculated preferences of one person and the feed made from them.
    A cache: it can be deleted at any time."""

    __tablename__ = "recommendation_profiles"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    preferences: Mapped[dict] = mapped_column(JSON, nullable=False, default=dict)
    # [[listing id, reason], ...], best first.
    feed: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    # Changes with every new feed, so that the pages of two feeds never mix.
    feed_id: Mapped[str] = mapped_column(String(16), nullable=False, default="")
    # Something happened since that should change the feed.
    stale: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    computed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class LinkRecord(Base):
    """"People who liked A also liked B", for listings and for sections.
    Calculated in the background, and only from several people at once: no
    row says anything about one person."""

    __tablename__ = "recommendation_links"

    kind: Mapped[str] = mapped_column(String(8), primary_key=True)  # item, section
    source: Mapped[str] = mapped_column(String(160), primary_key=True)
    target: Mapped[str] = mapped_column(String(160), primary_key=True)
    score: Mapped[float] = mapped_column(Float, nullable=False)  # 0 to 1
    people: Mapped[int] = mapped_column(Integer, nullable=False)
