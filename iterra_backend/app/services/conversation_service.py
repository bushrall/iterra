"""The private chat between a buyer and a seller, and the view of their deal."""

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.errors import conflict, forbidden, invalid, not_found
from app.models.conversation import ConversationRecord, MessageRecord
from app.models.listing import ListingRecord
from app.models.user import UserRecord
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.listing_repository import ListingRepository
from app.repositories.user_repository import UserRepository
from app.schemas.conversation import ConversationRead, ConversationSnapshot, MessageRead
from app.schemas.deal import HandoverState, MeetingRead, OfferRead, ReservationSummary
from app.services.expiry_service import ExpiryService
from app.services.listing_service import ListingService
from app.services.notification_service import NotificationService
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService


class ConversationService:
    def __init__(self, db: Session, *, image_url_prefix: str | None = None) -> None:
        self._db = db
        self._repo = ConversationRepository(db)
        self._users = UserRepository(db)
        self._people = UserService(db)
        self._listings = ListingService(ListingRepository(db))
        self._notifications = NotificationService(db)
        self._uploads = UploadRegistry(db, image_url_prefix)
        self._expiry = ExpiryService(db)

    # ---- Access ----
    def require(self, conversation_id: int, user_id: int) -> ConversationRecord:
        """The conversation, if this person takes part in it. For anyone else
        it does not exist: the answer does not even confirm the id."""
        conversation = self._repo.by_id(conversation_id)
        if conversation is None or user_id not in (conversation.buyer_id, conversation.seller_id):
            raise not_found("Conversation")
        return conversation

    def require_contact(self, conversation: ConversationRecord, user_id: int) -> None:
        other = conversation.other(user_id)
        if self._users.is_blocked_between(user_id, other):
            raise forbidden("cannot_contact", "You cannot write to this person.")
        if self._users.by_id(other) is None:
            raise forbidden("account_closed", "This account is closed.")

    # ---- Reading ----
    def open(self, user: UserRecord, listing_id: int) -> ConversationSnapshot:
        """My conversation, as a buyer, about an item; created the first time."""
        existing = self._repo.of_buyer(listing_id, user.id)
        if existing is not None:
            return self.snapshot(existing.id, user.id)
        listing = self._db.get(ListingRecord, listing_id)
        if listing is None or listing.owner_id is None or listing.status == "removed":
            raise not_found("Listing")
        if listing.owner_id == user.id:
            raise invalid("own_listing", "This is your own item.")
        if listing.status == "sold":
            raise conflict("listing_sold", "This item is already sold.")
        seller = self._users.by_id(listing.owner_id)
        if seller is None:
            raise not_found("Listing")
        if self._users.is_blocked_between(user.id, seller.id):
            raise forbidden("cannot_contact", "You cannot write to this person.")
        if seller.contact_policy == "verifiedOnly" and not self._users.handover_counts([user.id]):
            raise forbidden("verified_only", "This person only accepts messages from members with a completed handover.")
        conversation = ConversationRecord(listing_id=listing.id, buyer_id=user.id, seller_id=seller.id)
        self._db.add(conversation)
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()  # opened twice at the same time
            conversation = self._repo.of_buyer(listing_id, user.id)
            assert conversation is not None
        return self.snapshot(conversation.id, user.id)

    def inbox(self, user_id: int) -> list[ConversationRead]:
        self._expiry.run(user_id=user_id)
        return self._views(self._repo.of_user(user_id), user_id)

    def snapshot(
        self, conversation_id: int, user_id: int, *, after_id: int | None = None, before_id: int | None = None
    ) -> ConversationSnapshot:
        conversation = self.require(conversation_id, user_id)
        self._expiry.run(listing_id=conversation.listing_id)
        messages, has_older = self._repo.messages(conversation_id, after_id=after_id, before_id=before_id)
        return ConversationSnapshot(
            conversation=self._views([conversation], user_id)[0],
            messages=[MessageRead.model_validate(m) for m in messages],
            has_older=has_older,
        )

    # ---- Writing ----
    def send(
        self, user: UserRecord, conversation_id: int, *, text: str, image_url: str | None, client_id: str | None
    ) -> ConversationSnapshot:
        self.require(conversation_id, user.id)
        conversation = self._repo.lock_conversation(conversation_id)
        if client_id and (sent := self._repo.message_by_client_id(conversation_id, user.id, client_id)):
            return self._after(sent.id, conversation_id, user.id)
        self.require_contact(conversation, user.id)
        if image_url:
            self._uploads.claim([image_url], user.id)
        message = self.add_message(
            conversation,
            sender_id=user.id,
            kind="photo" if image_url else "text",
            body=text,
            image_url=image_url,
            client_id=client_id,
        )
        listing = self._db.get(ListingRecord, conversation.listing_id)
        self._notifications.notify(
            conversation.other(user.id), "message", actor=user, listing=listing, conversation_id=conversation.id
        )
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()
            sent = self._repo.message_by_client_id(conversation_id, user.id, client_id or "")
            if sent is None:
                raise
            message = sent
        return self._after(message.id, conversation_id, user.id)

    def _after(self, message_id: int, conversation_id: int, user_id: int) -> ConversationSnapshot:
        """The snapshot starting with the message just sent."""
        return self.snapshot(conversation_id, user_id, after_id=message_id - 1)

    def mark_read(self, user_id: int, conversation_id: int, message_id: int) -> None:
        self.require(conversation_id, user_id)
        conversation = self._repo.lock_conversation(conversation_id)
        last = self._repo.last_messages([conversation_id]).get(conversation_id)
        upto = min(message_id, last.id if last else 0)
        if user_id == conversation.buyer_id:
            conversation.buyer_read_id = max(conversation.buyer_read_id, upto)
        else:
            conversation.seller_read_id = max(conversation.seller_read_id, upto)
        self._db.commit()

    def add_message(self, conversation: ConversationRecord, *, sender_id: int | None, kind: str, **fields) -> MessageRecord:
        """Adds an entry to the thread in the current transaction. The
        conversation must be locked: ids then follow the order of commits, so
        a phone asking for "everything after id N" never misses one."""
        message = MessageRecord(conversation_id=conversation.id, sender_id=sender_id, kind=kind, **fields)
        self._db.add(message)
        self._db.flush()
        conversation.updated_at = utcnow()
        return message

    # ---- Views ----
    def _views(self, conversations: list[ConversationRecord], me: int) -> list[ConversationRead]:
        if not conversations:
            return []
        ids = [c.id for c in conversations]
        people = self._people.public_users(c.other(me) for c in conversations)
        listings = self._listings.by_ids([c.listing_id for c in conversations])
        last = self._repo.last_messages(ids)
        unread = self._repo.unread_counts(ids, me)
        offers = self._repo.offers(ids)
        reservations = self._repo.reservations(ids)
        meetings = self._repo.meetings([r.id for r in reservations])
        handovers = self._repo.handovers([r.id for r in reservations])
        reviewed = self._repo.reviewed_handovers([h.id for h in handovers.values()], me)
        blocked = set(self._users.blocked_by(me))

        views = []
        for c in conversations:
            c_offers = [o for o in offers if o.conversation_id == c.id]
            accepted = [o for o in c_offers if o.status == "accepted"]
            c_reservations = [r for r in reservations if r.conversation_id == c.id]
            r_ids = {r.id for r in c_reservations}
            c_handovers = [h for r, h in handovers.items() if r in r_ids]
            done = next((h for h in c_handovers if h.completed_at is not None), None)
            active = next((r.id for r in c_reservations if r.status == "active"), None)
            running = handovers.get(active) if active is not None else None
            views.append(
                ConversationRead(
                    id=c.id,
                    listing=listings[c.listing_id],
                    buyer_id=c.buyer_id,
                    seller_id=c.seller_id,
                    other=people[c.other(me)],
                    unread_count=unread.get(c.id, 0),
                    other_read_id=c.seller_read_id if me == c.buyer_id else c.buyer_read_id,
                    last_message=MessageRead.model_validate(last[c.id]) if c.id in last else None,
                    updated_at=c.updated_at,
                    blocked_by_me=c.other(me) in blocked,
                    offers=[OfferRead.model_validate(o) for o in c_offers],
                    reservations=[ReservationSummary.model_validate(r) for r in c_reservations],
                    meetings=[MeetingRead.model_validate(m) for m in meetings if m.reservation_id in r_ids],
                    agreed_price=max(accepted, key=lambda o: o.id).amount if accepted else None,
                    handover=HandoverState(
                        issued_by_id=running.issued_by_id,
                        code_expires_at=running.code_expires_at,
                        attempts_left=running.attempts_left,
                    )
                    if running is not None
                    else None,
                    completed_handover_id=done.id if done else None,
                    reviewed_by_me=done is not None and done.id in reviewed,
                )
            )
        return views
