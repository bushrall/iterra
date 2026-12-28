"""Similar items: which listings are really comparable to one another."""

from dataclasses import replace

from sqlalchemy import case
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.errors import not_found
from app.models.listing import ListingRecord
from app.repositories.listing_repository import ListingRepository
from app.schemas.taste import SimilarItem, SimilarPage
from app.services.feature_loader import FeatureLoader
from app.services.listing_service import ListingService
from app.services.similarity import DEFAULT_WEIGHTS, RELATED_CATEGORIES, TIERS, compare

# Newest first, the same section before the rest: enough to choose from, and a
# bounded amount of work however large the marketplace becomes.
SAME_CATEGORY = 400
OTHER_CATEGORIES = 100


class SimilarService:
    def __init__(self, db: Session) -> None:
        self._db = db
        self._loader = FeatureLoader(db)
        self._listings = ListingService(ListingRepository(db))

    def page(self, listing_id: int, viewer_id: int | None, *, limit: int, offset: int, same_size: bool) -> SimilarPage:
        self._listings.read(listing_id, viewer_id)  # 404 if this person may not see it
        listing = self._db.get(ListingRecord, listing_id)
        if listing is None:
            raise not_found("Listing")
        visible = self._loader.visible(viewer_id).where(ListingRecord.id != listing_id)
        newest = (ListingRecord.created_at.desc(), ListingRecord.id.desc())
        same_section = case((ListingRecord.section == listing.section, 0), else_=1)
        candidates = list(
            self._db.scalars(
                visible.where(ListingRecord.category_id == listing.category_id)
                .order_by(same_section, *newest)
                .limit(SAME_CATEGORY)
            )
        )
        if related := RELATED_CATEGORIES.get(listing.category_id):
            candidates += self._db.scalars(
                visible.where(ListingRecord.category_id.in_(related)).order_by(*newest).limit(OTHER_CATEGORIES)
            )
        known = self._loader.of([listing, *candidates])
        mine = known[listing.id]
        if not mine.sizes:  # sold out: compare with the sizes it had
            mine = replace(mine, sizes=frozenset(v.size_key for v in self._listings.variants_of(listing) if v.size_key))
        weights = {**DEFAULT_WEIGHTS, **get_settings().similarity_weights}
        found = []
        for candidate in candidates:
            other = known[candidate.id]
            if same_size and not mine.sizes & other.sizes:
                continue
            match = compare(mine, other, weights)
            if match.tier is not None:
                found.append((TIERS.index(match.tier), -match.score, -candidate.id, match))
        found.sort(key=lambda x: x[:3])
        part = found[offset : offset + limit]
        views = self._listings.by_ids([-x[2] for x in part])
        return SimilarPage(
            items=[
                SimilarItem(listing=views[-minus_id], tier=match.tier, score=round(match.score, 3))
                for _, _, minus_id, match in part
            ],
            total=len(found),
            has_size=bool(mine.sizes),
        )
