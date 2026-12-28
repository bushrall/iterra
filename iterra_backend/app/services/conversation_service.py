"""The private chat between a buyer and a seller, and the view of their deal."""

from datetime import datetime, timedelta

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.core.config import get_settings
from app.core.errors import ApiError, conflict, forbidden, invalid, not_found
from app.models.conversation import (
    ConversationRecord,
    ConversationStateRecord,
    HiddenMessageRecord,
    MessageRecord,
)
from app.models.listing import ListingRecord
from app.models.user import UserRecord
from app.repositories.conversation_repository import OPEN_STATUSES, ConversationRepository
from app.repositories.listing_repository import ListingRepository
from app.repositories.user_repository import UserRepository
from app.schemas.conversation import ConversationRead, ConversationSnapshot, MessageRead
from app.schemas.deal import HandoverState, MeetingRead, OfferRead, ReservationSummary
from app.services.expiry_service import ExpiryService
from app.services.listing_service import ListingService
from app.services.notification_service import NotificationService
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService

DELETED_TEXT = {
    "en": "This message was deleted",
    "fr": "Ce message a été supprimé",
    "ar": "تم حذف هذه الرسالة",
}


def _until(message: MessageRecord, minutes: int) -> datetime:
    """The end of the time allowed to change a message (0: no limit)."""
    return as_utc(message.created_at) + (timedelta(minutes=minutes) if minutes else timedelta(days=36500))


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
        settings = get_settings()
        self._edit_minutes = settings.message_edit_minutes
        self._delete_minutes = settings.message_delete_minutes

    # ---- Access ----
    def require(self, conversation_id: int, user_id: int) -> ConversationRecord:
        """The conversation, if this person takes part in it. For anyone else
        it does not exist: the answer does not even confirm the id."""
        conversation = self._repo.by_id(conversation_id)
        if conversation is None or user_id not in (conversation.buyer_id, conversation.seller_id):
            raise not_found("Conversation")
        # While one blocks the other, neither can open it.
        if self._users.is_blocked_between(conversation.buyer_id, conversation.seller_id):
            raise not_found("Conversation")
        return conversation

    def require_contact(self, conversation: ConversationRecord, user_id: int) -> None:
        other = conversation.other(user_id)
        if self._users.is_blocked_between(user_id, other):
            raise forbidden("cannot_contact", "You cannot write to this person.")
        person = self._users.by_id(other)
        if person is None or person.is_suspended():
            raise forbidden("account_closed", "This account is closed.")

    # ---- Reading ----
    def open(self, user: UserRecord, listing_id: int) -> ConversationSnapshot:
        """My conversation, as a buyer, about an item; created the first time."""
        listing = self._db.get(ListingRecord, listing_id)
        if listing is not None and listing.owner_id and self._users.is_blocked_between(user.id, listing.owner_id):
            raise forbidden("cannot_contact", "You cannot write to this person.")
        existing = self._repo.of_buyer(listing_id, user.id)
        if existing is not None:
            return self.snapshot(existing.id, user.id)
        if listing is None or listing.owner_id is None or listing.status == "removed":
            raise not_found("Listing")
        if listing.owner_id == user.id:
            raise invalid("own_listing", "This is your own item.")
        if listing.status == "sold":
            raise conflict("listing_sold", "This item is already sold.")
        seller = self._users.by_id(listing.owner_id)
        if seller is None or seller.is_suspended():
            raise not_found("Listing")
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
        conversations = self._repo.of_user(user_id)
        states = self._repo.states([c.id for c in conversations], user_id)
        pinned = [c for c in conversations if c.id in states and states[c.id].pinned_at is not None]
        pinned.sort(key=lambda c: as_utc(states[c.id].pinned_at), reverse=True)
        others = [c for c in conversations if c not in pinned]
        return self._views([*pinned, *others], user_id)

    def snapshot(
        self,
        conversation_id: int,
        user_id: int,
        *,
        after_id: int | None = None,
        before_id: int | None = None,
        after_revision: int | None = None,
    ) -> ConversationSnapshot:
        conversation = self.require(conversation_id, user_id)
        self._expiry.run(listing_id=conversation.listing_id)
        # The revision is read before the messages: a change made in between
        # is then sent twice, never missed.
        view = self._views([conversation], user_id)[0]
        messages, has_older = self._repo.messages(conversation_id, user_id, after_id=after_id, before_id=before_id)
        changed = (
            self._repo.changed_messages(conversation_id, user_id, after_revision)
            if after_revision is not None and after_revision < view.revision
            else []
        )
        language = self._language(user_id)
        return ConversationSnapshot(
            conversation=view,
            messages=[self._message(m, user_id, language) for m in messages],
            has_older=has_older,
            changed=[self._message(m, user_id, language) for m in changed],
        )

    def _language(self, user_id: int) -> str:
        user = self._users.by_id(user_id)
        return user.language if user else "en"

    def _message(self, m: MessageRecord, me: int, language: str) -> MessageRead:
        view = MessageRead.model_validate(m)
        if m.deleted_at is not None:
            # Also understood by apps from before messages could be deleted.
            return view.model_copy(update={"body": DELETED_TEXT.get(language, DELETED_TEXT["en"]), "image_url": None})
        if m.sender_id != me or m.kind not in ("text", "photo"):
            return view
        return view.model_copy(
            update={
                "editable_until": _until(m, self._edit_minutes) if m.kind == "text" else None,
                "deletable_until": _until(m, self._delete_minutes),
            }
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

    def _own_message(self, message_id: int, user_id: int) -> tuple[MessageRecord, ConversationRecord]:
        """A text or photo of a conversation of mine, both rows up to date and
        the conversation locked."""
        found = self._db.get(MessageRecord, message_id)
        if found is None:
            raise not_found("Message")
        try:
            self.require(found.conversation_id, user_id)
        except ApiError:
            raise not_found("Message") from None
        conversation = self._repo.lock_conversation(found.conversation_id)
        self._db.refresh(found)
        if found.kind not in ("text", "photo"):
            raise forbidden("not_a_message", "Offers, reservations and notices stay in the conversation.")
        return found, conversation

    def edit(self, user: UserRecord, message_id: int, text: str) -> ConversationSnapshot:
        message, conversation = self._own_message(message_id, user.id)
        if message.sender_id != user.id:
            raise forbidden("not_your_message", "Only its author can edit a message.")
        if message.deleted_at is not None:
            raise conflict("message_deleted", "This message was deleted.")
        if message.kind != "text":
            raise forbidden("not_a_message", "Only a text can be edited.")
        if message.body != text:
            self.require_contact(conversation, user.id)
            if utcnow() > _until(message, self._edit_minutes):
                raise conflict("edit_too_late", "This message can no longer be edited.")
            message.body = text
            message.edited_at = utcnow()
            self._bump(conversation, message)
        self._db.commit()
        return self._with(message, conversation, user.id)

    def delete_message(self, user: UserRecord, message_id: int, *, for_everyone: bool) -> ConversationSnapshot:
        message, conversation = self._own_message(message_id, user.id)
        if for_everyone:
            if message.sender_id != user.id:
                raise forbidden("not_your_message", "Only its author can delete a message for everyone.")
            if message.deleted_at is None:
                if utcnow() > _until(message, self._delete_minutes):
                    raise conflict("delete_too_late", "This message can no longer be deleted for everyone.")
                if message.image_url:
                    self._uploads.release([message.image_url])
                # Erased, not just marked: nothing can show it again.
                message.body = ""
                message.image_url = None
                message.deleted_at = utcnow()
                self._bump(conversation, message)
        elif self._db.get(HiddenMessageRecord, (user.id, message.id)) is None:
            self._db.add(HiddenMessageRecord(user_id=user.id, message_id=message.id))
        self._db.commit()
        return self._with(message, conversation, user.id)

    @staticmethod
    def _bump(conversation: ConversationRecord, message: MessageRecord) -> None:
        conversation.revision += 1
        message.revision = conversation.revision

    def _with(self, message: MessageRecord, conversation: ConversationRecord, user_id: int) -> ConversationSnapshot:
        """The conversation without its messages, except the one that changed."""
        return self.snapshot(
            conversation.id,
            user_id,
            after_id=self._repo.last_id(conversation.id),
            after_revision=message.revision - 1 if message.revision else None,
        )

    # ---- My inbox ----
    def _state(self, conversation_id: int, user_id: int) -> ConversationStateRecord:
        state = self._db.get(ConversationStateRecord, (user_id, conversation_id))
        if state is None:
            state = ConversationStateRecord(user_id=user_id, conversation_id=conversation_id, cleared_id=0)
            self._db.add(state)
        return state

    def organise(self, user_id: int, conversation_id: int, *, pinned: bool | None, flagged: bool | None) -> ConversationRead:
        self.require(conversation_id, user_id)
        self._repo.lock_conversation(conversation_id)
        state = self._state(conversation_id, user_id)
        if pinned is not None:
            state.pinned_at = (state.pinned_at or utcnow()) if pinned else None
        if flagged is not None:
            state.flagged_at = (state.flagged_at or utcnow()) if flagged else None
        self._db.commit()
        return self._views([self.require(conversation_id, user_id)], user_id)[0]

    def delete_for(self, user_id: int, conversation_id: int) -> None:
        """Removes the conversation from this person's inbox only. A newer
        message brings it back, without what was deleted."""
        self.require(conversation_id, user_id)
        conversation = self._repo.lock_conversation(conversation_id)
        if any(r.status in OPEN_STATUSES for r in self._repo.reservations([conversation_id])):
            raise conflict("reservation_open", "Finish or cancel the reservation first.")
        state = self._state(conversation_id, user_id)
        state.cleared_id = self._repo.last_id(conversation_id)
        state.pinned_at = state.flagged_at = None
        self._read_up_to(conversation, user_id, state.cleared_id)
        self._db.commit()

    def mark_read(self, user_id: int, conversation_id: int, message_id: int) -> None:
        self.require(conversation_id, user_id)
        conversation = self._repo.lock_conversation(conversation_id)
        self._read_up_to(conversation, user_id, min(message_id, self._repo.last_id(conversation_id)))
        self._db.commit()

    def _read_up_to(self, conversation: ConversationRecord, user_id: int, upto: int) -> None:
        self._notifications.messages_were_read(user_id, conversation.id)
        if user_id == conversation.buyer_id:
            conversation.buyer_read_id = max(conversation.buyer_read_id, upto)
        else:
            conversation.seller_read_id = max(conversation.seller_read_id, upto)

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
        last = self._repo.last_messages(ids, me)
        states = self._repo.states(ids, me)
        language = self._language(me)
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
            # With several units, a buyer can come back after a purchase: the
            # latest reservation says where the two people stand.
            latest = c_reservations[-1] if c_reservations else None
            done = handovers.get(latest.id) if latest is not None and latest.status == "completed" else None
            sales = [as_utc(r.closed_at) for r in c_reservations if r.status == "completed" and r.closed_at]
            if sales and latest is not None and latest.status != "completed":  # offers used up by an earlier sale
                accepted = [o for o in accepted if o.closed_at and as_utc(o.closed_at) > max(sales)]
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
                    last_message=self._message(last[c.id], me, language) if c.id in last else None,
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
                    pinned=c.id in states and states[c.id].pinned_at is not None,
                    flagged=c.id in states and states[c.id].flagged_at is not None,
                    revision=c.revision,
                )
            )
        return views
