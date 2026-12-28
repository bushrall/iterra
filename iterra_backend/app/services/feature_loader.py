"""Listings that may be shown to somebody, with their features."""

from collections.abc import Iterable

from sqlalchemy import Select, select
from sqlalchemy.orm import Session

from app.models.listing import ListingRecord
from app.repositories.listing_repository import ListingFilter, ListingRepository
from app.services.listing_features import Features, features
from app.services.stock_service import StockService


class FeatureLoader:
    def __init__(self, db: Session) -> None:
        self._db = db

    @staticmethod
    def visible(viewer_id: int | None, *, own: bool = False) -> Select:
        """What this person could reserve now. The same rules as the search
        (blocks, suspensions, removed items), without sold-out items and, unless
        `own`, without theirs."""
        query = ListingRepository.apply(select(ListingRecord), ListingFilter(statuses=("active",), viewer_id=viewer_id))
        if viewer_id is not None and not own:
            query = query.where(ListingRecord.owner_id != viewer_id)
        return query

    def of(self, listings: Iterable[ListingRecord]) -> dict[int, Features]:
        listings = list(listings)
        stock = StockService(self._db)
        variants, stocks = stock.variants(listings), stock.of(listings)
        result = {}
        for listing in listings:
            left = stocks[listing.id]
            choices = [(v.size_key, v.color_key) for v in variants.get(listing.id, ()) if left.left(v.id) > 0]
            result[listing.id] = features(listing, choices)
        return result
