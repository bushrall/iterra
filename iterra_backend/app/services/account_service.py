"""What ends a person's running deals: closing the account, blocking somebody,
a suspension."""

from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.errors import invalid, not_found
from app.models.draft import DraftRecord
from app.models.listing import ListingRecord
from app.models.social import BlockRecord
from app.models.user import UserRecord
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.user_repository import UserRepository
from app.services.deal_service import DealService
from app.services.notification_service import NotificationService
from app.services.recommendation_service import RecommendationService
from app.services.stock_service import StockService
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService


class AccountService:
    def __init__(self, db: Session, *, image_url_prefix: str | None = None) -> None:
        self._db = db
        self._repo = ConversationRepository(db)
        self._deals = DealService(db)
        self._uploads = UploadRegistry(db)
        self._users = UserService(db, image_url_prefix=image_url_prefix)

    def close(self, user: UserRecord) -> None:
        """All or nothing: reservations are released, listings taken down and
        personal data erased in one transaction. The caller has checked that
        the person proved who they are."""
        self._deals.end_all(user)
        own = select(ListingRecord.id).where(ListingRecord.owner_id == user.id, ListingRecord.status != "sold")
        for listing_id in self._db.scalars(own.order_by(ListingRecord.id)).all():
            self.take_down(listing_id, user)
        self._users.anonymise(user)
        RecommendationService(self._db).forget(user.id)
        self._db.execute(delete(DraftRecord).where(DraftRecord.owner_id == user.id))
        self._db.commit()

    def take_down(self, listing_id: int, by: UserRecord) -> ListingRecord:
        """Removes a listing whatever its running deals (the caller commits).
        Also a sold-out one: its owner could otherwise put it back on sale."""
        listing = self._repo.lock_listing(listing_id)
        if listing.status == "removed":
            return listing
        for active in self._repo.active_reservations(listing.id):
            self._deals.release(active, self._repo.lock_conversation(active.conversation_id), listing, by)
        listing.status = "removed"
        if not StockService(self._db).of([listing])[listing.id].sold:  # else its sales still show them
            self._uploads.release(list(listing.image_refs))
        self._deals.close_other_deals(listing, "listing_removed")
        return listing

    def suspend(self, user: UserRecord) -> None:
        """Signs a suspended person out and frees the people who were dealing
        with them (the caller commits)."""
        self._deals.end_all(user)
        UserRepository(self._db).delete_sessions(user.id)

    def block(self, user: UserRecord, other_id: int) -> None:
        """From now on the two people do not exist for each other. What was
        running between them ends in the same transaction."""
        if other_id == user.id:
            raise invalid("cannot_block_yourself", "You cannot block yourself.")
        if self._db.get(UserRecord, other_id) is None:
            raise not_found("User")
        if self._db.get(BlockRecord, (user.id, other_id)) is not None:
            return
        self._deals.end_all(user, with_id=other_id)
        self._db.add(BlockRecord(blocker_id=user.id, blocked_id=other_id))
        NotificationService(self._db).silence_between(user.id, other_id)
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()  # already blocked by a parallel request
