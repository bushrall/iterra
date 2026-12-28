"""ORM model of the sizes and colors of a listing."""

from sqlalchemy import JSON, CheckConstraint, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base


class VariantRecord(Base):
    """One combination a buyer can choose, with its own units. A listing
    without any is a single kind of item, counted by `listings.quantity`; with
    variants, `listings.quantity` is always the sum of theirs."""

    __tablename__ = "listing_variants"
    __table_args__ = (
        UniqueConstraint("listing_id", "size_key", "color_key", name="uq_listing_variants_choice"),
        CheckConstraint("initial_quantity >= 0", name="ck_listing_variants_initial_quantity"),
        CheckConstraint("quantity >= 0", name="ck_listing_variants_quantity"),
        CheckConstraint("size_key <> '' OR color_key <> ''", name="ck_listing_variants_not_empty"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id"), nullable=False)
    position: Mapped[int] = mapped_column(Integer, nullable=False)
    # The English text in lower case: what makes two choices the same. Empty:
    # this listing has no choice of size (or of color).
    size_key: Mapped[str] = mapped_column(String(120), nullable=False)
    color_key: Mapped[str] = mapped_column(String(120), nullable=False)
    # {"en", "fr", "ar"}, like the attributes of a listing.
    size: Mapped[dict | None] = mapped_column(JSON(none_as_null=True))
    color: Mapped[dict | None] = mapped_column(JSON(none_as_null=True))
    # Same meaning as on the listing.
    initial_quantity: Mapped[int] = mapped_column(Integer, nullable=False)
    quantity: Mapped[int] = mapped_column(Integer, nullable=False)
