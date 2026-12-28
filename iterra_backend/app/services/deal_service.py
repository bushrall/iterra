"""The rules of a sale: offers, reservation, meeting, handover, reviews.

Every action follows the same steps: check that the person takes part, close
what has expired, lock the item then the conversation, check the rules, write
the change with its chat entry and its notifications in one transaction.

An action repeated by the same person (a retry after a lost answer) returns
the current state instead of failing or happening twice.
"""

from datetime import datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.core.errors import ApiError, conflict, forbidden, invalid, not_found
from app.core.reference import MAX_TOTAL
from app.core.security import hash_handover_code, new_handover_code, new_salt, same_digest
from app.models.conversation import ConversationRecord
from app.models.deal import HandoverRecord, MeetingRecord, OfferRecord, ReservationRecord, ReviewRecord
from app.models.listing import ListingRecord
from app.models.user import UserRecord
from app.repositories.conversation_repository import OPEN_STATUSES, ConversationRepository
from app.repositories.listing_repository import ListingRepository
from app.repositories.taste_repository import mark_outdated
from app.schemas.conversation import ConversationSnapshot
from app.schemas.deal import (
    HandoverCode,
    HandoverRead,
    MeetingRead,
    ReservationRead,
    ReservationRequest,
    ReservationSummary,
    ReviewRead,
    VariantChoice,
)
from app.services.conversation_service import ConversationService
from app.services.expiry_service import ExpiryService, cancel_meetings
from app.services.listing_service import ListingService
from app.services.notification_service import NotificationService
from app.services.stock_service import Stock, StockService
from app.services.user_service import UserService

OFFER_LIFETIME = timedelta(hours=48)
# A request waits this long for the seller's answer.
REQUEST_LIFETIME = timedelta(hours=48)
# A confirmed reservation holds the item this long.
RESERVATION_LIFETIME = timedelta(hours=24)
# An agreed meeting keeps the item reserved until a little after it.
MEETING_GRACE = timedelta(hours=3)
MEETING_MAX_AHEAD = timedelta(days=7)
# Requests and confirmed reservations together.
MAX_OPEN_RESERVATIONS = 5
CODE_LIFETIME = timedelta(minutes=10)
CODE_ATTEMPTS = 3


class DealService:
    def __init__(self, db: Session) -> None:
        self._db = db
        self._repo = ConversationRepository(db)
        self._chat = ConversationService(db)
        self._listings = ListingService(ListingRepository(db))
        self._people = UserService(db)
        self._notifications = NotificationService(db)
        self._expiry = ExpiryService(db)
        self._stock = StockService(db)

    # ---- Steps shared by every action ----
    def _begin(self, conversation_id: int, user_id: int) -> tuple[ConversationRecord, ListingRecord]:
        conversation = self._chat.require(conversation_id, user_id)
        self._expiry.run(listing_id=conversation.listing_id)
        listing = self._repo.lock_listing(conversation.listing_id)
        return self._repo.lock_conversation(conversation_id), listing

    def _finish(self, conversation: ConversationRecord, user_id: int) -> ConversationSnapshot:
        conversation_id = conversation.id
        try:
            self._db.commit()
        except IntegrityError:
            # A unique index refused what a parallel request had just done.
            self._db.rollback()
            raise conflict("changed_meanwhile", "The deal changed meanwhile. Refresh and try again.") from None
        return self._chat.snapshot(conversation_id, user_id)

    def _require_open(self, listing: ListingRecord) -> None:
        if listing.status == "sold":
            raise conflict("listing_sold", "This item is already sold.")
        if listing.status == "removed":
            raise conflict("listing_removed", "This item was taken down.")

    def _require_available(self, listing: ListingRecord) -> None:
        self._require_open(listing)
        if listing.status == "reserved":
            raise conflict("listing_reserved", "This item is already reserved.")

    def _require_units(self, listing: ListingRecord, quantity: int, variant_id: int | None) -> None:
        self._require_available(listing)
        left = self._stock.available(listing, variant_id)
        if left == 0 and variant_id is not None:
            raise conflict("variant_unavailable", "This size or color is not available.")
        if quantity > left:
            raise conflict("not_enough_stock", f"Only {left} left.", available=left)

    def _require_choice(self, listing: ListingRecord, variant_id: int | None) -> None:
        """The buyer chose one of the variants, if the listing has any."""
        known = {v.id for v in self._stock.variants([listing]).get(listing.id, ())}
        if known and variant_id is None:
            raise invalid("variant_required", "Choose a size or a color.")
        if variant_id is not None and variant_id not in known:
            raise not_found("Variant")

    def _tell(self, conversation: ConversationRecord, listing: ListingRecord, actor: UserRecord, kind: str, **params) -> None:
        self._notifications.notify(
            conversation.other(actor.id), kind, actor=actor, listing=listing, conversation_id=conversation.id, **params
        )

    # ---- Offers ----
    def _offer(self, offer_id: int, user_id: int) -> tuple[OfferRecord, ConversationRecord, ListingRecord]:
        found = self._db.get(OfferRecord, offer_id)
        if found is None:
            raise not_found("Offer")
        try:
            conversation, listing = self._begin(found.conversation_id, user_id)
        except ApiError as e:
            raise (not_found("Offer") if e.code == "not_found" else e) from None
        self._db.refresh(found)
        return found, conversation, listing

    def _repeated_offer(self, conversation_id: int, user_id: int, client_id: str | None) -> bool:
        return client_id is not None and (
            self._db.scalar(
                select(OfferRecord.id).where(
                    OfferRecord.conversation_id == conversation_id,
                    OfferRecord.sender_id == user_id,
                    OfferRecord.client_id == client_id,
                )
            )
            is not None
        )

    def _add_offer(
        self,
        user: UserRecord,
        conversation: ConversationRecord,
        listing: ListingRecord,
        amount: int,
        client_id: str | None,
        counter_to: OfferRecord | None,
    ) -> None:
        self._chat.require_contact(conversation, user.id)
        self._require_available(listing)
        if self._repo.pending_reservation(conversation.id) is not None:
            raise conflict("reservation_pending", "A reservation request is waiting for an answer.")
        if self._repo.active_reservation(conversation.id) is not None:
            raise conflict("listing_reserved", "These two people already have a reservation.")
        if not listing.open_to_offers:
            raise conflict("offers_not_accepted", "The price of this item is fixed.")
        if amount > listing.price:
            raise invalid("offer_too_high", "An offer cannot be higher than the asking price.")
        if counter_to is not None:
            counter_to.status = "countered"
            counter_to.closed_at = utcnow()
            self._db.flush()  # frees the "one pending offer" slot first
        offer = OfferRecord(
            conversation_id=conversation.id,
            sender_id=user.id,
            amount=amount,
            counter_to_id=counter_to.id if counter_to else None,
            client_id=client_id,
            expires_at=utcnow() + OFFER_LIFETIME,
        )
        self._db.add(offer)
        self._db.flush()
        self._chat.add_message(conversation, sender_id=user.id, kind="offer", offer_id=offer.id)
        self._tell(conversation, listing, user, "offer_countered" if counter_to else "offer_received", amount=amount)

    def make_offer(self, user: UserRecord, conversation_id: int, amount: int, client_id: str | None) -> ConversationSnapshot:
        conversation, listing = self._begin(conversation_id, user.id)
        if self._repeated_offer(conversation_id, user.id, client_id):
            return self._finish(conversation, user.id)
        if self._repo.pending_offer(conversation_id) is not None:
            raise conflict("offer_pending", "Answer or withdraw the current offer first.")
        self._add_offer(user, conversation, listing, amount, client_id, None)
        return self._finish(conversation, user.id)

    def counter_offer(self, user: UserRecord, offer_id: int, amount: int, client_id: str | None) -> ConversationSnapshot:
        offer, conversation, listing = self._offer(offer_id, user.id)
        if self._repeated_offer(conversation.id, user.id, client_id):
            return self._finish(conversation, user.id)
        self._require_answerable(offer, user.id)
        self._add_offer(user, conversation, listing, amount, client_id, offer)
        return self._finish(conversation, user.id)

    @staticmethod
    def _require_answerable(offer: OfferRecord, user_id: int) -> None:
        if offer.sender_id == user_id:
            raise forbidden("own_offer", "You cannot answer your own offer.")
        _require_pending(offer)

    def accept_offer(self, user: UserRecord, offer_id: int) -> ConversationSnapshot:
        offer, conversation, listing = self._offer(offer_id, user.id)
        if offer.status == "accepted" and offer.sender_id != user.id:
            return self._finish(conversation, user.id)
        self._require_answerable(offer, user.id)
        self._chat.require_contact(conversation, user.id)
        self._require_available(listing)
        self._close_offer(offer, "accepted")
        self._chat.add_message(conversation, sender_id=user.id, kind="event", event="offer_accepted", offer_id=offer.id)
        self._tell(conversation, listing, user, "offer_accepted", amount=offer.amount)
        return self._finish(conversation, user.id)

    def decline_offer(self, user: UserRecord, offer_id: int) -> ConversationSnapshot:
        offer, conversation, listing = self._offer(offer_id, user.id)
        if offer.status == "declined" and offer.sender_id != user.id:
            return self._finish(conversation, user.id)
        self._require_answerable(offer, user.id)
        self._close_offer(offer, "declined")
        self._chat.add_message(conversation, sender_id=user.id, kind="event", event="offer_declined", offer_id=offer.id)
        self._tell(conversation, listing, user, "offer_declined", amount=offer.amount)
        return self._finish(conversation, user.id)

    def withdraw_offer(self, user: UserRecord, offer_id: int) -> ConversationSnapshot:
        offer, conversation, listing = self._offer(offer_id, user.id)
        if offer.sender_id != user.id:
            raise forbidden("not_your_offer", "Only the person who made the offer can withdraw it.")
        if offer.status == "withdrawn":
            return self._finish(conversation, user.id)
        _require_pending(offer)
        self._close_offer(offer, "withdrawn")
        self._chat.add_message(conversation, sender_id=user.id, kind="event", event="offer_withdrawn", offer_id=offer.id)
        self._tell(conversation, listing, user, "offer_withdrawn", amount=offer.amount)
        return self._finish(conversation, user.id)

    @staticmethod
    def _close_offer(offer: OfferRecord, status: str) -> None:
        offer.status = status
        offer.closed_at = utcnow()

    # ---- Reservations ----
    def reserve(
        self, user: UserRecord, conversation_id: int, quantity: int = 1, variant_id: int | None = None
    ) -> ConversationSnapshot:
        """The buyer asks for one or more units. Nothing is held until the
        seller accepts: several buyers may ask, and the item stays for sale."""
        conversation, listing = self._begin(conversation_id, user.id)
        if user.id != conversation.buyer_id:
            raise forbidden("buyer_only", "Only the buyer can reserve the item.")
        current = self._repo.active_reservation(conversation.id) or self._repo.pending_reservation(conversation.id)
        if current is not None:
            if (current.quantity, current.variant_id) != (quantity, variant_id):
                raise conflict("reservation_pending", "Withdraw the current request first to ask for something else.")
            return self._finish(conversation, user.id)
        self._chat.require_contact(conversation, user.id)
        self._require_choice(listing, variant_id)
        self._require_units(listing, quantity, variant_id)
        # Locked so that two parallel requests cannot both pass the limit.
        self._db.scalar(select(UserRecord.id).where(UserRecord.id == user.id).with_for_update(key_share=True))
        open_count = self._db.scalar(
            select(func.count())
            .select_from(ReservationRecord)
            .where(ReservationRecord.buyer_id == user.id, ReservationRecord.status.in_(OPEN_STATUSES))
        )
        if (open_count or 0) >= MAX_OPEN_RESERVATIONS:
            raise conflict("too_many_reservations", f"At most {MAX_OPEN_RESERVATIONS} items can be reserved at once.")
        pending = self._repo.pending_offer(conversation.id)
        if pending is not None:  # asking settles the negotiation
            self._close_offer(pending, "withdrawn" if pending.sender_id == user.id else "declined")
        accepted = self._repo.accepted_offer(conversation.id)
        total = (accepted.amount if accepted else listing.price) * quantity
        if total > MAX_TOTAL:
            raise invalid("total_too_high", "This is too much for one reservation.")
        reservation = ReservationRecord(
            conversation_id=conversation.id,
            listing_id=listing.id,
            buyer_id=user.id,
            variant_id=variant_id,
            quantity=quantity,
            price=total,
            expires_at=utcnow() + REQUEST_LIFETIME,
        )
        self._db.add(reservation)
        self._db.flush()
        mark_outdated(self._db, user.id)
        self._chat.add_message(conversation, sender_id=user.id, kind="reservation", reservation_id=reservation.id)
        self._tell(conversation, listing, user, "reservation_requested", amount=reservation.price, reservation=reservation)
        return self._finish(conversation, user.id)

    def accept_reservation(self, user: UserRecord, reservation_id: int) -> ConversationSnapshot:
        """The seller confirms: the units are held for this buyer, and whoever
        asked for more than what is left now is told. The listing is locked, so
        two answers can never promise the same unit."""
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        self._require_seller(conversation, user)
        if reservation.status == "active":
            return self._finish(conversation, user.id)
        _require_requested(reservation)
        self._chat.require_contact(conversation, user.id)
        self._require_units(listing, reservation.quantity, reservation.variant_id)
        now = utcnow()
        reservation.status = "active"
        reservation.answered_at = now
        reservation.expires_at = now + RESERVATION_LIFETIME
        stock = self._stock.settle(listing, "reserved", reservation.quantity, reservation=reservation, actor_id=user.id)
        self._chat.add_message(
            conversation, sender_id=user.id, kind="event", event="reservation_confirmed", reservation_id=reservation.id
        )
        self._tell(conversation, listing, user, "reservation_confirmed", amount=reservation.price, reservation=reservation)
        self._close_requests(listing, stock)
        return self._finish(conversation, user.id)

    def reject_reservation(self, user: UserRecord, reservation_id: int) -> ConversationSnapshot:
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        self._require_seller(conversation, user)
        if reservation.status == "rejected":
            return self._finish(conversation, user.id)
        _require_requested(reservation)
        self._close_request(reservation, "rejected")
        reservation.answered_at = reservation.closed_at
        self._chat.add_message(
            conversation, sender_id=user.id, kind="event", event="reservation_rejected", reservation_id=reservation.id
        )
        self._tell(conversation, listing, user, "reservation_rejected", reservation=reservation)
        return self._finish(conversation, user.id)

    @staticmethod
    def _require_seller(conversation: ConversationRecord, user: UserRecord) -> None:
        if user.id != conversation.seller_id:
            raise forbidden("seller_only", "Only the seller can answer a reservation request.")

    @staticmethod
    def _close_request(reservation: ReservationRecord, status: str) -> None:
        reservation.status = status
        reservation.closed_at = utcnow()

    def stock_went_down(self, listing: ListingRecord, stock: Stock) -> None:
        """The seller changed the stock, in the current transaction."""
        if listing.status == "sold":
            self.close_other_deals(listing, "listing_sold")
        else:
            self._close_requests(listing, stock)

    def _close_requests(self, listing: ListingRecord, stock: Stock | None = None) -> None:
        """Closes the waiting requests that the stock can no longer satisfy
        (without a stock: all of them, the item is gone)."""
        self._db.flush()
        for request in self._repo.pending_reservations_of_listing(listing.id):
            left = stock.left(request.variant_id) if stock is not None else 0
            if request.quantity <= left:
                continue
            event = "reservation_not_enough" if left > 0 else "reservation_unavailable"
            conversation = self._repo.lock_conversation(request.conversation_id)
            self._close_request(request, "rejected")
            self._chat.add_message(conversation, sender_id=None, kind="event", event=event, reservation_id=request.id)
            self._notifications.notify(
                request.buyer_id, event, listing=listing, conversation_id=conversation.id, variant=request.variant
            )

    def _reservation(self, reservation_id: int, user_id: int) -> tuple[ReservationRecord, ConversationRecord, ListingRecord]:
        found = self._db.get(ReservationRecord, reservation_id)
        if found is None:
            raise not_found("Reservation")
        try:
            conversation, listing = self._begin(found.conversation_id, user_id)
        except ApiError as e:
            raise (not_found("Reservation") if e.code == "not_found" else e) from None
        self._db.refresh(found)
        return found, conversation, listing

    def cancel_reservation(self, user: UserRecord, reservation_id: int) -> ConversationSnapshot:
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        if reservation.status == "cancelled":
            return self._finish(conversation, user.id)
        if reservation.status == "pending":
            _require_requested(reservation)
            if user.id != conversation.buyer_id:
                raise forbidden("buyer_only", "The seller accepts or rejects a request.")
            self.withdraw_request(reservation, conversation, listing, user)
            return self._finish(conversation, user.id)
        _require_active(reservation)
        self.release(reservation, conversation, listing, user)
        return self._finish(conversation, user.id)

    def release(
        self, reservation: ReservationRecord, conversation: ConversationRecord, listing: ListingRecord, user: UserRecord
    ) -> None:
        """Cancels an active reservation in the current transaction: its units
        are for sale again."""
        reservation.status = "cancelled"
        reservation.closed_at = utcnow()
        reservation.cancelled_by_id = user.id
        self._stock.settle(listing, "released", reservation.quantity, reservation=reservation, actor_id=user.id)
        cancel_meetings(self._repo, reservation.id)
        self._chat.add_message(
            conversation, sender_id=user.id, kind="event", event="reservation_cancelled", reservation_id=reservation.id
        )
        self._tell(conversation, listing, user, "reservation_cancelled", reservation=reservation)

    def withdraw_request(
        self, reservation: ReservationRecord, conversation: ConversationRecord, listing: ListingRecord, user: UserRecord
    ) -> None:
        """Takes a waiting request back in the current transaction."""
        self._close_request(reservation, "cancelled")
        reservation.cancelled_by_id = user.id
        self._chat.add_message(
            conversation,
            sender_id=user.id,
            kind="event",
            event="reservation_request_cancelled",
            reservation_id=reservation.id,
        )
        self._tell(conversation, listing, user, "reservation_request_cancelled", reservation=reservation)

    def end_all(self, user: UserRecord, *, with_id: int | None = None) -> None:
        """Ends every running deal of a person (or only those with one other
        person) in the current transaction. Items are locked in a fixed order,
        like every other change of a deal."""
        conversations = self._repo.with_open_deals(user.id, with_id)
        for listing_id in sorted({c.listing_id for c in conversations}):
            listing = self._repo.lock_listing(listing_id)
            for conversation in (c for c in conversations if c.listing_id == listing_id):
                self._repo.lock_conversation(conversation.id)
                for reservation in self._repo.reservations([conversation.id]):
                    if reservation.status == "active":
                        self.release(reservation, conversation, listing, user)
                    elif reservation.status == "pending" and user.id == conversation.buyer_id:
                        self.withdraw_request(reservation, conversation, listing, user)
                    elif reservation.status == "pending":
                        self._close_request(reservation, "rejected")
                        self._tell(conversation, listing, user, "reservation_rejected", reservation=reservation)
                offer = self._repo.pending_offer(conversation.id)
                if offer is not None:
                    self._close_offer(offer, "withdrawn" if offer.sender_id == user.id else "declined")
                self._db.flush()

    # ---- Meetings ----
    def suggest_meeting(self, user: UserRecord, reservation_id: int, place: str, starts_at: datetime) -> ConversationSnapshot:
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        _require_active(reservation)
        self._chat.require_contact(conversation, user.id)
        now = utcnow()
        if starts_at <= now:
            raise invalid("meeting_in_the_past", "Choose a time in the future.")
        if starts_at > now + MEETING_MAX_AHEAD:
            raise invalid("meeting_too_far", f"Meet within {MEETING_MAX_AHEAD.days} days.")
        for earlier in self._repo.meetings([reservation.id]):
            if earlier.status == "pending":
                if (earlier.proposer_id, earlier.place, as_utc(earlier.starts_at)) == (user.id, place, as_utc(starts_at)):
                    return self._finish(conversation, user.id)
                earlier.status = "replaced"
        meeting = MeetingRecord(reservation_id=reservation.id, proposer_id=user.id, place=place, starts_at=as_utc(starts_at))
        self._db.add(meeting)
        self._db.flush()
        self._chat.add_message(conversation, sender_id=user.id, kind="meeting", meeting_id=meeting.id)
        self._tell(conversation, listing, user, "meeting_suggested")
        return self._finish(conversation, user.id)

    def answer_meeting(self, user: UserRecord, meeting_id: int, *, agree: bool) -> ConversationSnapshot:
        meeting = self._db.get(MeetingRecord, meeting_id)
        if meeting is None:
            raise not_found("Meeting")
        try:
            reservation, conversation, listing = self._reservation(meeting.reservation_id, user.id)
        except ApiError as e:
            raise (not_found("Meeting") if e.code == "not_found" else e) from None
        self._db.refresh(meeting)
        if meeting.proposer_id == user.id:
            raise forbidden("own_meeting", "The other person has to answer.")
        answer = "agreed" if agree else "declined"
        if meeting.status == answer:
            return self._finish(conversation, user.id)
        _require_active(reservation)
        if meeting.status != "pending":
            raise conflict("meeting_closed", "This suggestion is no longer open.")
        if agree:
            if as_utc(meeting.starts_at) <= utcnow():
                raise conflict("meeting_in_the_past", "This time has passed. Suggest another one.")
            for other in self._repo.meetings([reservation.id]):
                if other.status == "agreed":
                    other.status = "replaced"
            reservation.expires_at = max(as_utc(reservation.expires_at), as_utc(meeting.starts_at) + MEETING_GRACE)
        meeting.status = answer
        event = "meeting_agreed" if agree else "meeting_declined"
        self._chat.add_message(conversation, sender_id=user.id, kind="event", event=event, meeting_id=meeting.id)
        self._tell(conversation, listing, user, event)
        return self._finish(conversation, user.id)

    # ---- Handover ----
    def issue_code(self, user: UserRecord, reservation_id: int) -> HandoverCode:
        """A new six-digit code. It replaces the previous one, whoever asked
        for it, and is returned only in this answer."""
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        _require_active(reservation)
        code, salt = new_handover_code(), new_salt()
        expires_at = utcnow() + CODE_LIFETIME
        handover = self._repo.handovers([reservation.id]).get(reservation.id)
        if handover is None:
            handover = HandoverRecord(
                reservation_id=reservation.id,
                listing_id=listing.id,
                buyer_id=conversation.buyer_id,
                seller_id=conversation.seller_id,
                price=reservation.price,
            )
            self._db.add(handover)
        handover.issued_by_id = user.id
        handover.code_hash = hash_handover_code(code, salt)
        handover.code_salt = salt
        handover.code_expires_at = expires_at
        handover.attempts_left = CODE_ATTEMPTS
        # The two people are together now: the reservation must outlive the code.
        reservation.expires_at = max(as_utc(reservation.expires_at), expires_at + timedelta(minutes=5))
        self._finish(conversation, user.id)
        return HandoverCode(code=code, expires_at=expires_at, attempts=CODE_ATTEMPTS)

    def confirm_code(self, user: UserRecord, reservation_id: int, code: str) -> ConversationSnapshot:
        """The other person types the code: the units are sold, for good. The
        listing is sold out only if nothing else is left or held."""
        reservation, conversation, listing = self._reservation(reservation_id, user.id)
        if reservation.status == "completed":
            raise conflict("handover_completed", "This handover is already confirmed.")
        _require_active(reservation)
        handover = self._repo.handovers([reservation.id]).get(reservation.id)
        if handover is None or handover.code_hash is None or handover.code_salt is None:
            raise conflict("no_code", "The other person has to show a code first.")
        if handover.issued_by_id == user.id:
            raise forbidden("own_code", "The other person has to type your code.")
        now = utcnow()
        if handover.attempts_left <= 0:
            raise conflict("code_locked", "Too many wrong codes. Ask for a new one.", attempts_left=0)
        if handover.code_expires_at is None or as_utc(handover.code_expires_at) <= now:
            raise conflict("code_expired", "This code has expired. Ask for a new one.")
        if not same_digest(hash_handover_code(code, handover.code_salt), handover.code_hash):
            handover.attempts_left -= 1
            left = handover.attempts_left
            self._db.commit()
            if left <= 0:
                raise conflict("code_locked", "Too many wrong codes. Ask for a new one.", attempts_left=0)
            raise ApiError(422, "wrong_code", "Wrong code.", extra={"attempts_left": left})

        handover.completed_at = now
        handover.code_hash = handover.code_salt = handover.code_expires_at = None
        reservation.status = "completed"
        reservation.closed_at = now
        self._stock.settle(listing, "sold", reservation.quantity, reservation=reservation, actor_id=user.id)
        self._chat.add_message(
            conversation, sender_id=user.id, kind="event", event="handover_completed", reservation_id=reservation.id
        )
        for person in (conversation.buyer_id, conversation.seller_id):
            self._notifications.notify(
                person,
                "handover_completed",
                listing=listing,
                conversation_id=conversation.id,
                handover_id=handover.id,
                amount=handover.price,
                reservation=reservation,
            )
        if listing.status == "sold":
            self.close_other_deals(listing, "listing_sold", except_id=conversation.id)
        return self._finish(conversation, user.id)

    def close_other_deals(self, listing: ListingRecord, event: str, *, except_id: int | None = None) -> None:
        """The item is gone: closes the requests and pending offers of
        everybody else."""
        self._close_requests(listing)
        for other in self._repo.of_listing(listing.id):
            if other.id == except_id:
                continue
            offer = self._repo.pending_offer(other.id)
            if offer is None:
                continue
            other = self._repo.lock_conversation(other.id)
            self._close_offer(offer, "expired")
            self._chat.add_message(other, sender_id=None, kind="event", event=event, offer_id=offer.id)

    # ---- Reviews ----
    def review(self, user: UserRecord, handover_id: int, rating: int, comment: str) -> ReviewRead:
        handover = self._db.get(HandoverRecord, handover_id)
        if handover is None or user.id not in (handover.buyer_id, handover.seller_id):
            raise not_found("Handover")
        if handover.completed_at is None:
            raise conflict("handover_not_completed", "Confirm the handover first.")
        already = conflict("already_reviewed", "You already reviewed this handover.")
        if self._repo.reviewed_handovers([handover.id], user.id):
            raise already
        subject_id = handover.seller_id if user.id == handover.buyer_id else handover.buyer_id
        record = ReviewRecord(
            handover_id=handover.id, author_id=user.id, subject_id=subject_id, rating=rating, comment=comment
        )
        self._db.add(record)
        listing = self._db.get(ListingRecord, handover.listing_id)
        assert listing is not None
        self._notifications.notify(
            subject_id, "review_received", actor=user, listing=listing, handover_id=handover.id, rating=rating
        )
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()
            raise already from None
        return self._review_view(record, listing.title, self._people.public_users([user.id]))

    @staticmethod
    def _review_view(record: ReviewRecord, title: str, people: dict) -> ReviewRead:
        return ReviewRead(
            id=record.id,
            handover_id=record.handover_id,
            author=people[record.author_id],
            subject_id=record.subject_id,
            rating=record.rating,
            comment=record.comment,
            item_title=title,
            created_at=record.created_at,
        )

    # ---- Lists ----
    def reviews_about(self, user_id: int, viewer_id: int | None = None) -> list[ReviewRead]:
        hidden = self._people.hidden_from(viewer_id)
        rows = [(r, title) for r, title in self._repo.reviews_about(user_id) if r.author_id not in hidden]
        people = self._people.public_users(r.author_id for r, _ in rows)
        return [self._review_view(r, title, people) for r, title in rows]

    def reservations_of(self, buyer_id: int) -> list[ReservationRead]:
        self._expiry.run(user_id=buyer_id)
        rows = self._repo.reservations_of_buyer(buyer_id)
        listings = self._listings.by_ids([r.listing_id for r in rows])
        agreed = {m.reservation_id: m for m in self._repo.meetings([r.id for r in rows]) if m.status == "agreed"}
        return [
            ReservationRead(
                **ReservationSummary.model_validate(r).model_dump(),
                listing=listings[r.listing_id],
                meeting=MeetingRead.model_validate(agreed[r.id]) if r.id in agreed else None,
            )
            for r in rows
        ]

    def requests_to(self, seller_id: int) -> list[ReservationRequest]:
        """Reservations of my items, those waiting for my answer first."""
        self._expiry.run(user_id=seller_id)
        rows = self._repo.reservations_of_seller(seller_id)
        listings = self._listings.by_ids([r.listing_id for r in rows])
        buyers = self._people.public_users(r.buyer_id for r in rows)
        agreed = {m.reservation_id: m for m in self._repo.meetings([r.id for r in rows]) if m.status == "agreed"}
        hidden = self._people.hidden_from(seller_id)
        return [
            ReservationRequest(
                **ReservationSummary.model_validate(r).model_dump(),
                listing=listings[r.listing_id],
                buyer=buyers[r.buyer_id],
                meeting=MeetingRead.model_validate(agreed[r.id]) if r.id in agreed else None,
            )
            for r in rows
            if r.buyer_id not in hidden
        ]

    def handovers_of(self, user_id: int) -> list[HandoverRead]:
        rows = self._repo.completed_handovers_of(user_id)
        listings = self._listings.by_ids([h.listing_id for h in rows])
        people = self._people.public_users(i for h in rows for i in (h.buyer_id, h.seller_id))
        reviewed = self._repo.reviewed_handovers([h.id for h in rows], user_id)
        reservations = {
            r.id: r
            for r in self._db.scalars(
                select(ReservationRecord).where(ReservationRecord.id.in_([h.reservation_id for h in rows]))
            )
        }
        return [
            HandoverRead(
                id=h.id,
                conversation_id=reservations[h.reservation_id].conversation_id,
                listing=listings[h.listing_id],
                buyer=people[h.buyer_id],
                seller=people[h.seller_id],
                variant=(
                    VariantChoice.model_validate(reservations[h.reservation_id].variant)
                    if reservations[h.reservation_id].variant
                    else None
                ),
                quantity=reservations[h.reservation_id].quantity,
                price=h.price,
                completed_at=h.completed_at,
                reviewed_by_me=h.id in reviewed,
            )
            for h in rows
            if h.completed_at is not None
        ]


def _require_pending(offer: OfferRecord) -> None:
    if offer.status == "expired" or (offer.status == "pending" and as_utc(offer.expires_at) <= utcnow()):
        raise conflict("offer_expired", "This offer has expired.")
    if offer.status != "pending":
        raise conflict("offer_closed", "This offer was already answered.")


def _require_requested(reservation: ReservationRecord) -> None:
    if reservation.status == "expired" or (
        reservation.status == "pending" and as_utc(reservation.expires_at) <= utcnow()
    ):
        raise conflict("reservation_expired", "This request has expired.")
    if reservation.status != "pending":
        raise conflict("reservation_closed", "This request was already answered.")


def _require_active(reservation: ReservationRecord) -> None:
    if reservation.status == "expired" or (
        reservation.status == "active" and as_utc(reservation.expires_at) <= utcnow()
    ):
        raise conflict("reservation_expired", "This reservation has expired.")
    if reservation.status == "pending":
        raise conflict("reservation_pending", "The seller has not accepted this request yet.")
    if reservation.status != "active":
        raise conflict("reservation_closed", "This reservation is over.")
