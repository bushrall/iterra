"""Business rules of listings, between the routes and the repository."""

from collections.abc import Iterable

from sqlalchemy.exc import IntegrityError

from app.core.errors import conflict, not_found
from app.core.reference import ListingStatus
from app.models.listing import ListingRecord
from app.models.social import FavouriteRecord
from app.repositories.listing_repository import DuplicatePublishKey, ListingFilter, ListingRepository
from app.schemas.listing import ListingCreate, ListingPage, ListingRead, ListingUpdate
from app.services.notification_service import NotificationService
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
        # When Cloudinary is configured, image_refs must be images of this
        # account (as returned by POST /uploads/images).
        self._image_url_prefix = image_url_prefix
        self._uploads = UploadRegistry(repository.db, image_url_prefix)

    # ---- Reading ----
    def views(self, records: Iterable[ListingRecord]) -> list[ListingRead]:
        records = list(records)
        sellers = UserService(self._db).public_users(r.owner_id for r in records if r.owner_id is not None)
        saved = self._repository.favourite_counts(r.id for r in records)
        return [
            ListingRead.model_validate(r).model_copy(
                update={"seller": sellers.get(r.owner_id) if r.owner_id else None, "favourite_count": saved.get(r.id, 0)}
            )
            for r in records
        ]

    def list_listings(self, f: ListingFilter, *, limit: int, offset: int) -> ListingPage:
        items = self.views(self._repository.search(f, limit=limit, offset=offset))
        return ListingPage(items=items, count=len(items), total=self._repository.count(f))

    def read(self, listing_id: int) -> ListingRead:
        record = self._repository.by_id(listing_id)
        if record is None or record.owner_id is None or record.status == ListingStatus.REMOVED.value:
            raise not_found("Listing")
        return self.views([record])[0]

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
        record = ListingRecord(
            title=data.title,
            description=data.description,
            price=data.price,
            category_id=data.category_id,
            condition=data.condition.value,
            wilaya_id=data.wilaya_id,
            owner_id=owner_id,
            seller_id=str(owner_id),
            open_to_offers=data.open_to_offers,
            status=ListingStatus.ACTIVE.value,
            photo_count=data.photo_count,
            image_refs=list(data.image_refs),
            attributes=[a.model_dump() for a in data.attributes],
        )
        try:
            stored = self._repository.add(record, publish_key=publish_key)
        except DuplicatePublishKey:
            # A concurrent request with the same key won the race.
            existing = self._replayed(publish_key or "", owner_id)
            assert existing is not None
            return existing, False
        return self.views([stored])[0], True

    # ---- Changing my own listing ----
    def _own(self, listing_id: int, owner_id: int) -> ListingRecord:
        """The listing, locked. Somebody else's answers like an unknown one."""
        record = self._repository.lock(listing_id)
        if record is None or record.owner_id != owner_id or record.status == ListingStatus.REMOVED.value:
            raise not_found("Listing")
        if record.status == ListingStatus.SOLD.value:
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
        if record.price < old_price:
            notifications = NotificationService(self._db)
            for user_id in self._repository.people_who_saved(record.id):
                if user_id != owner_id:
                    notifications.notify(user_id, "price_drop", listing=record, amount=record.price)
        self._db.commit()
        return self.views([record])[0]

    def remove(self, listing_id: int, owner_id: int) -> None:
        from app.services.deal_service import DealService  # the two services use each other

        record = self._own(listing_id, owner_id)
        record.status = ListingStatus.REMOVED.value
        self._uploads.release(list(record.image_refs))
        DealService(self._db).close_other_deals(record, "listing_removed")
        self._db.commit()

    # ---- Favourites ----
    def add_favourite(self, user_id: int, listing_id: int) -> None:
        self.read(listing_id)
        if self._db.get(FavouriteRecord, (user_id, listing_id)) is None:
            self._db.add(FavouriteRecord(user_id=user_id, listing_id=listing_id))
            try:
                self._db.commit()
            except IntegrityError:
                self._db.rollback()  # saved twice at the same time

    def remove_favourite(self, user_id: int, listing_id: int) -> None:
        row = self._db.get(FavouriteRecord, (user_id, listing_id))
        if row is not None:
            self._db.delete(row)
            self._db.commit()

    def favourites(self, user_id: int) -> list[ListingRead]:
        return self.views(self._repository.favourites_of(user_id))
