"""ORM model of the listings table."""

from datetime import datetime, timezone

from sqlalchemy import JSON, Boolean, CheckConstraint, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.reference import ListingStatus
from app.database import Base


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class ListingRecord(Base):
    __tablename__ = "listings"
    __table_args__ = (
        CheckConstraint("price > 0", name="ck_listings_price_positive"),
        CheckConstraint("photo_count >= 1", name="ck_listings_photo_count"),
        CheckConstraint("initial_quantity >= 1", name="ck_listings_initial_quantity"),
        CheckConstraint("quantity >= 0", name="ck_listings_quantity"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    title: Mapped[str] = mapped_column(String(80), nullable=False)
    description: Mapped[str] = mapped_column(Text, nullable=False, default="")
    price: Mapped[int] = mapped_column(Integer, nullable=False)  # whole DZD
    category_id: Mapped[str] = mapped_column(String(32), nullable=False, index=True)
    # English name of the section ("Laptops"), copied from `attributes` so that
    # the database can search by it. Null: published without one.
    section: Mapped[str | None] = mapped_column(String(120), index=True)
    condition: Mapped[str] = mapped_column(String(24), nullable=False)
    wilaya_id: Mapped[str] = mapped_column(String(32), nullable=False, index=True)
    # The account that published the item. Null for the listings of Sprint 1,
    # which were published before accounts existed.
    owner_id: Mapped[int | None] = mapped_column(ForeignKey("users.id", name="fk_listings_owner_id"), index=True)
    # Sprint 1's unauthenticated seller id. Now always the owner's id as text.
    seller_id: Mapped[str] = mapped_column(String(64), nullable=False, index=True)
    open_to_offers: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    status: Mapped[str] = mapped_column(String(16), nullable=False, default=ListingStatus.ACTIVE.value)
    # Identical units offered when it was published, and offered in all so far
    # (what the seller added or took away since included). What is reserved,
    # sold and left is counted from the reservations: see StockService, which
    # also decides `status` whenever the stock changes.
    initial_quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=1, server_default="1")
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=1, server_default="1")
    photo_count: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    # HTTPS URLs of the photos on Cloudinary, in display order.
    image_refs: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    # Category details: [{"label": {"en","fr","ar"}, "value": {"en","fr","ar"}}].
    attributes: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utcnow, index=True)
