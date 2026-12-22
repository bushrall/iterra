"""Closing an account, which also ends the person's running deals."""

from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.models.conversation import ConversationRecord
from app.models.deal import OfferRecord
from app.models.listing import ListingRecord
from app.models.user import UserRecord
from app.repositories.conversation_repository import ConversationRepository
from app.services.deal_service import DealService
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService


class AccountService:
    def __init__(self, db: Session, *, image_url_prefix: str | None = None) -> None:
        self._db = db
        self._repo = ConversationRepository(db)
        self._deals = DealService(db)
        self._uploads = UploadRegistry(db)
        self._users = UserService(db, image_url_prefix=image_url_prefix)

    def close(self, user: UserRecord, password: str) -> None:
        """All or nothing: reservations are released, listings taken down and
        personal data erased in one transaction."""
        self._users.require_password(user, password)
        conversations = list(
            self._db.scalars(
                select(ConversationRecord)
                .where(or_(ConversationRecord.buyer_id == user.id, ConversationRecord.seller_id == user.id))
                .order_by(ConversationRecord.listing_id, ConversationRecord.id)
            )
        )
        own = list(self._db.scalars(select(ListingRecord).where(ListingRecord.owner_id == user.id)))
        # Items first, in a fixed order, like every other change of a deal.
        for listing_id in sorted({c.listing_id for c in conversations} | {item.id for item in own}):
            listing = self._repo.lock_listing(listing_id)
            reservation = self._repo.active_reservation(listing_id)
            for conversation in (c for c in conversations if c.listing_id == listing_id):
                self._repo.lock_conversation(conversation.id)
                if reservation is not None and reservation.conversation_id == conversation.id:
                    self._deals.release(reservation, conversation, listing, user)
                offer = self._db.scalar(
                    select(OfferRecord).where(
                        OfferRecord.conversation_id == conversation.id, OfferRecord.status == "pending"
                    )
                )
                if offer is not None:
                    offer.status = "withdrawn" if offer.sender_id == user.id else "declined"
            if listing.owner_id == user.id and listing.status != "sold":
                listing.status = "removed"
                self._uploads.release(list(listing.image_refs))
        self._users.anonymise(user)
        self._db.commit()
