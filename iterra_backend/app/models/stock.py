"""ORM model of the stock history."""

from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class StockMovementRecord(Base):
    """One change of a listing's stock. Only ever added to: it explains the
    figures and is never used to calculate them (see StockService)."""

    __tablename__ = "stock_movements"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    listing_id: Mapped[int] = mapped_column(ForeignKey("listings.id"), nullable=False, index=True)
    # Whose units, when the listing has sizes or colors. `available` below is
    # then what was left of this one.
    variant_id: Mapped[int | None] = mapped_column(
        ForeignKey("listing_variants.id", name="fk_stock_movements_variant_id")
    )
    # published, adjusted, reserved, released, sold
    kind: Mapped[str] = mapped_column(String(16), nullable=False)
    # How many units. Negative only when the seller took some away.
    units: Mapped[int] = mapped_column(Integer, nullable=False)
    # What was left for new buyers after the change.
    available: Mapped[int] = mapped_column(Integer, nullable=False)
    reservation_id: Mapped[int | None] = mapped_column(ForeignKey("reservations.id"))
    # Null: the server itself (a reservation ran out).
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
