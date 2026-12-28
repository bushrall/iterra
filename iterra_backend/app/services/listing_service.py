"""Business rules of listings, between the routes and the repository."""

from collections.abc import Iterable

from sqlalchemy.exc import IntegrityError

from app.core.errors import conflict, invalid, not_found
from app.core.reference import MAX_VARIANTS, ListingStatus
from app.models.listing import ListingRecord
from app.models.social import FavouriteRecord
from app.models.variant import VariantRecord
from app.repositories.listing_repository import DuplicatePublishKey, ListingFilter, ListingRepository
from app.repositories.taste_repository import mark_outdated
from app.schemas.listing import (
    ListingCreate,
    ListingPage,
    ListingRead,
    ListingUpdate,
    StockChange,
    StockMovement,
    StockRead,
    VariantCreate,
    VariantRead,
)
from app.services.listing_features import section_of
from app.services.notification_service import NotificationService
from app.services.stock_service import Stock, StockService, availability
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService


class ListingRejected(Exception):
    """The listing breaks a rule that depends on the server's settings."""

    def __init__(self, field: str, message: str) -> None:
        super().__init__(message)
        self.field = field
        self.message = message


class ListingService:
    def __init__(self, repository: ListingRepository, *, image_url_prefix: str | None = None) -> None:
        self._repository = repository
        self._db = repository.db
        self._stock = StockService(repository.db)
        # When Cloudinary is configured, image_refs must be images of this
        # account (as returned by POST /uploads/images).
        self._image_url_prefix = image_url_prefix
        self._uploads = UploadRegistry(repository.db, image_url_prefix)

    # ---- Reading ----
    def views(self, records: Iterable[ListingRecord]) -> list[ListingRead]:
        records = list(records)
        sellers = UserService(self._db).public_users(r.owner_id for r in records if r.owner_id is not None)
        saved = self._repository.favourite_counts(r.id for r in records)
        stocks = self._stock.of(records)
        variants = self._stock.variants(records)
        views = []
        for r in records:
            stock = stocks[r.id]
            # Only an active listing has something to give.
            available = stock.available if r.status == ListingStatus.ACTIVE.value else 0
            views.append(
                ListingRead.model_validate(r).model_copy(
                    update={
                        "seller": sellers.get(r.owner_id) if r.owner_id else None,
                        "favourite_count": saved.get(r.id, 0),
                        "available_quantity": available,
                        "reserved_quantity": stock.reserved,
                        "sold_quantity": stock.sold,
                        "availability": availability(r.status, available),
                        "variants": [_variant_view(r, v, stock.variants[v.id]) for v in variants.get(r.id, ())],
                    }
                )
            )
        return views

    def list_listings(self, f: ListingFilter, *, limit: int, offset: int) -> ListingPage:
        items = self.views(self._repository.search(f, limit=limit, offset=offset))
        return ListingPage(items=items, count=len(items), total=self._repository.count(f))

    def read(self, listing_id: int, viewer_id: int | None = None) -> ListingRead:
        record = self._repository.by_id(listing_id)
        if record is None or record.owner_id is None or record.status == ListingStatus.REMOVED.value:
            raise not_found("Listing")
        if not UserService(self._db).can_see(viewer_id, record.owner_id):
            raise not_found("Listing")
        return self.views([record])[0]

    def variants_of(self, record: ListingRecord) -> list[VariantRecord]:
        return self._stock.variants([record]).get(record.id, [])

    def by_ids(self, listing_ids: Iterable[int]) -> dict[int, ListingRead]:
        return {v.id: v for v in self.views(self._repository.by_ids(listing_ids))}

    def of_owner(self, owner_id: int, *, statuses: tuple[str, ...]) -> list[ListingRead]:
        return self.views(self._repository.of_owner(owner_id, statuses))

    # ---- Publishing ----
    def publish(self, data: ListingCreate, owner_id: int) -> ListingRead:
        """Stores a new listing. Every new listing starts as active."""
        return self.publish_once(data, owner_id, publish_key=None)[0]

    def _replayed(self, publish_key: str, owner_id: int) -> ListingRead | None:
        existing = self._repository.by_publish_key(publish_key)
        if existing is None:
            return None
        if existing.owner_id != owner_id:
            raise conflict("publish_key_taken", "This publication key was already used.")
        return self.views([existing])[0]

    def publish_once(self, data: ListingCreate, owner_id: int, *, publish_key: str | None) -> tuple[ListingRead, bool]:
        """Like publish. With a `publish_key`, sending the same key again
        returns the listing stored the first time instead of a duplicate.
        Returns the listing and whether this call created it."""
        prefix = self._image_url_prefix
        if prefix and any(not ref.startswith(prefix) for ref in data.image_refs):
            raise ListingRejected("image_refs", "image references must be images uploaded through /uploads/images")
        if publish_key is not None:
            existing = self._replayed(publish_key, owner_id)
            if existing is not None:
                return existing, False
        if data.image_refs:
            self._uploads.claim(list(data.image_refs), owner_id)
        quantity = sum(v.quantity for v in data.variants) if data.variants else data.quantity
        attributes = [a.model_dump() for a in data.attributes]
        record = ListingRecord(
            title=data.title,
            description=data.description,
            price=data.price,
            category_id=data.category_id,
            section=section_of(attributes),
            condition=data.condition.value,
            wilaya_id=data.wilaya_id,
            owner_id=owner_id,
            seller_id=str(owner_id),
            open_to_offers=data.open_to_offers,
            status=ListingStatus.ACTIVE.value,
            initial_quantity=quantity,
            quantity=quantity,
            photo_count=data.photo_count,
            image_refs=list(data.image_refs),
            attributes=attributes,
        )
        try:
            variants = [_variant_record(v, position) for position, v in enumerate(data.variants)]
            stored = self._repository.add(record, variants=variants, publish_key=publish_key)
        except DuplicatePublishKey:
            # A concurrent request with the same key won the race.
            existing = self._replayed(publish_key or "", owner_id)
            assert existing is not None
            return existing, False
        return self.views([stored])[0], True

    # ---- Changing my own listing ----
    def _own(self, listing_id: int, owner_id: int, *, sold_out: bool = False) -> ListingRecord:
        """The listing, locked. Somebody else's answers like an unknown one."""
        record = self._repository.lock(listing_id)
        if record is None or record.owner_id != owner_id or record.status == ListingStatus.REMOVED.value:
            raise not_found("Listing")
        if record.status == ListingStatus.SOLD.value and not sold_out:
            raise conflict("listing_sold", "This item is already sold.")
        if record.status == ListingStatus.RESERVED.value:
            raise conflict("listing_reserved", "This item is reserved. Cancel the reservation first.")
        return record

    def update(self, listing_id: int, owner_id: int, data: ListingUpdate) -> ListingRead:
        record = self._own(listing_id, owner_id)
        changes = data.model_dump(exclude_unset=True, exclude_none=True, mode="json")
        images = changes.get("image_refs")
        if images is not None:
            self._uploads.claim([u for u in images if u not in record.image_refs], owner_id)
            self._uploads.release([u for u in record.image_refs if u not in images])
            record.photo_count = len(images)
        old_price = record.price
        for name, value in changes.items():
            setattr(record, name, value)
        if "attributes" in changes:
            record.section = section_of(record.attributes)
        if record.price < old_price:
            notifications = NotificationService(self._db)
            for user_id in self._repository.people_who_saved(record.id):
                if user_id != owner_id:
                    notifications.notify(user_id, "price_drop", listing=record, amount=record.price)
        self._db.commit()
        return self.views([record])[0]

    def remove(self, listing_id: int, owner_id: int) -> None:
        from app.services.deal_service import DealService  # the two services use each other

        record = self._own(listing_id, owner_id, sold_out=True)
        stock = self._stock.of([record])[record.id]
        if stock.reserved:
            raise conflict("listing_reserved", "Some units are reserved. Cancel the reservations first.")
        if stock.status == ListingStatus.SOLD.value and stock.sold:  # part of both people's history
            raise conflict("listing_sold", "This item is already sold.")
        record.status = ListingStatus.REMOVED.value
        if not stock.sold:  # else its sales still show them
            self._uploads.release(list(record.image_refs))
        DealService(self._db).close_other_deals(record, "listing_removed")
        self._db.commit()

    # ---- Stock ----
    def _own_stock(self, record: ListingRecord | None, owner_id: int) -> ListingRecord:
        if record is None or record.owner_id != owner_id or record.status == ListingStatus.REMOVED.value:
            raise not_found("Listing")
        return record

    def stock(self, listing_id: int, owner_id: int) -> StockRead:
        record = self._own_stock(self._repository.by_id(listing_id), owner_id)
        return StockRead(
            listing=self.views([record])[0],
            history=[StockMovement.model_validate(m) for m in self._stock.history(listing_id)],
        )

    def change_stock(self, listing_id: int, owner_id: int, data: StockChange) -> StockRead:
        """The seller says how many units are left for new buyers. Reserved and
        sold units are not touched, so they can never be promised twice.
        Refused if the stock moved since the seller looked at it."""
        from app.services.deal_service import DealService  # the two services use each other
        from app.services.expiry_service import ExpiryService

        ExpiryService(self._db).run(listing_id=listing_id)
        record = self._own_stock(self._repository.lock(listing_id), owner_id)
        variants = {v.id: v for v in self._stock.variants([record]).get(record.id, ())}
        if variants and data.variant_id is None:
            raise invalid("variant_required", "Say which size or color.")
        if data.variant_id is not None and data.variant_id not in variants:
            raise not_found("Variant")
        current = self._stock.available(record, data.variant_id)
        if current != data.available:  # else: a retry after a lost answer
            if current != data.expected:
                raise conflict("stock_changed", "The stock changed meanwhile.", available=current)
            change = data.available - current
            record.quantity += change
            if data.variant_id is not None:
                variants[data.variant_id].quantity += change
            stock = self._stock.settle(record, "adjusted", change, variant_id=data.variant_id, actor_id=owner_id)
            DealService(self._db).stock_went_down(record, stock)
            self._db.commit()
        return self.stock(listing_id, owner_id)

    def add_variant(self, listing_id: int, owner_id: int, data: VariantCreate) -> StockRead:
        """Another size or color of a listing that already offers a choice."""
        record = self._own_stock(self._repository.lock(listing_id), owner_id)
        known = self._stock.variants([record]).get(record.id, [])
        if not known:
            raise conflict("no_variants", "This listing was published without sizes or colors.")
        if (known[0].size is None, known[0].color is None) != (data.size is None, data.color is None):
            raise invalid("variant_mismatch", "Give the same choices as the other variants.")
        if data.key in {(v.size_key, v.color_key) for v in known}:
            raise conflict("variant_exists", "This listing already has this size and color.")
        if len(known) >= MAX_VARIANTS:
            raise conflict("too_many_variants", f"At most {MAX_VARIANTS} variants.")
        variant = _variant_record(data, known[-1].position + 1)
        variant.listing_id = record.id
        self._db.add(variant)
        self._db.flush()
        record.quantity += data.quantity
        if data.quantity:
            self._stock.settle(record, "adjusted", data.quantity, variant_id=variant.id, actor_id=owner_id)
        self._db.commit()
        return self.stock(listing_id, owner_id)

    # ---- Favourites ----
    def add_favourite(self, user_id: int, listing_id: int) -> None:
        self.read(listing_id, user_id)
        if self._db.get(FavouriteRecord, (user_id, listing_id)) is None:
            self._db.add(FavouriteRecord(user_id=user_id, listing_id=listing_id))
            mark_outdated(self._db, user_id)
            try:
                self._db.commit()
            except IntegrityError:
                self._db.rollback()  # saved twice at the same time

    def remove_favourite(self, user_id: int, listing_id: int) -> None:
        row = self._db.get(FavouriteRecord, (user_id, listing_id))
        if row is not None:
            self._db.delete(row)
            mark_outdated(self._db, user_id)
            self._db.commit()

    def favourites(self, user_id: int) -> list[ListingRead]:
        return self.views(self._repository.favourites_of(user_id))


def _variant_record(data: VariantCreate, position: int) -> VariantRecord:
    size_key, color_key = data.key
    return VariantRecord(
        position=position,
        size_key=size_key,
        color_key=color_key,
        size=data.size.model_dump() if data.size else None,
        color=data.color.model_dump() if data.color else None,
        initial_quantity=data.quantity,
        quantity=data.quantity,
    )


def _variant_view(listing: ListingRecord, variant: VariantRecord, stock: Stock) -> VariantRead:
    removed = listing.status == ListingStatus.REMOVED.value
    available = 0 if removed else stock.available
    return VariantRead(
        id=variant.id,
        size=variant.size,
        color=variant.color,
        quantity=variant.quantity,
        available_quantity=available,
        reserved_quantity=stock.reserved,
        sold_quantity=stock.sold,
        availability=availability(listing.status if removed else stock.status, available),
    )
