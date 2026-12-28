"""Closes offers and reservations whose time is over.

It runs in two places, with the same code: before anyone reads or changes a
deal (so an expired one can never be used, even if the background loop is
late or the server was asleep) and in the background loop (so the item is
released and people are told even if nobody opens the conversation).
"""

from datetime import datetime

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.models.conversation import ConversationRecord, MessageRecord
from app.models.deal import OfferRecord, ReservationRecord
from app.repositories.conversation_repository import OPEN_STATUSES, ConversationRepository
from app.services.notification_service import NotificationService
from app.services.stock_service import StockService


class ExpiryService:
    def __init__(self, db: Session) -> None:
        self._db = db
        self._repo = ConversationRepository(db)
        self._notifications = NotificationService(db)
        self._stock = StockService(db)

    def run(self, *, listing_id: int | None = None, user_id: int | None = None) -> int:
        """Closes everything due (of one item or one person, if given), one
        transaction per item. Returns how many offers and reservations closed."""
        now = utcnow()
        # Plain reads first: usually nothing is due and nothing gets locked.
        offers = (
            select(ConversationRecord.listing_id)
            .join(OfferRecord, OfferRecord.conversation_id == ConversationRecord.id)
            .where(OfferRecord.status == "pending", OfferRecord.expires_at <= now)
        )
        reservations = (
            select(ConversationRecord.listing_id)
            .join(ReservationRecord, ReservationRecord.conversation_id == ConversationRecord.id)
            .where(ReservationRecord.status.in_(OPEN_STATUSES), ReservationRecord.expires_at <= now)
        )
        due: set[int] = set()
        for query in (offers, reservations):
            if listing_id is not None:
                query = query.where(ConversationRecord.listing_id == listing_id)
            if user_id is not None:
                query = query.where((ConversationRecord.buyer_id == user_id) | (ConversationRecord.seller_id == user_id))
            due.update(self._db.scalars(query))
        closed = 0
        for item in sorted(due):
            closed += self._close_for_item(item, now)
            self._db.commit()
        return closed

    def _close_for_item(self, listing_id: int, now: datetime) -> int:
        listing = self._repo.lock_listing(listing_id)
        closed = 0
        # Checked again under the lock: a parallel run may have closed them.
        for reservation in self._repo.active_reservations(listing_id):
            if as_utc(reservation.expires_at) > now:
                continue
            conversation = self._repo.lock_conversation(reservation.conversation_id)
            reservation.status = "expired"
            reservation.closed_at = now
            self._stock.settle(listing, "released", reservation.quantity, reservation=reservation)
            cancel_meetings(self._repo, reservation.id)
            self._event(conversation, "reservation_expired", now, reservation_id=reservation.id)
            for person in (conversation.buyer_id, conversation.seller_id):
                self._notifications.notify(
                    person,
                    "reservation_expired",
                    listing=listing,
                    conversation_id=conversation.id,
                    reservation=reservation,
                )
            closed += 1
        for request in self._repo.pending_reservations_of_listing(listing_id):
            if as_utc(request.expires_at) > now:
                continue
            conversation = self._repo.lock_conversation(request.conversation_id)
            request.status = "expired"
            request.closed_at = now
            self._event(conversation, "reservation_request_expired", now, reservation_id=request.id)
            self._notifications.notify(
                request.buyer_id,
                "reservation_request_expired",
                listing=listing,
                conversation_id=conversation.id,
                reservation=request,
            )
            closed += 1
        due_offers = self._db.scalars(
            select(OfferRecord)
            .join(ConversationRecord, ConversationRecord.id == OfferRecord.conversation_id)
            .where(
                ConversationRecord.listing_id == listing_id,
                OfferRecord.status == "pending",
                OfferRecord.expires_at <= now,
            )
            .order_by(OfferRecord.conversation_id)
        ).all()
        for offer in due_offers:
            conversation = self._repo.lock_conversation(offer.conversation_id)
            offer.status = "expired"
            offer.closed_at = now
            self._event(conversation, "offer_expired", now, offer_id=offer.id)
            self._notifications.notify(
                offer.sender_id, "offer_expired", listing=listing, conversation_id=conversation.id, amount=offer.amount
            )
            closed += 1
        return closed

    def _event(self, conversation: ConversationRecord, event: str, now: datetime, **refs) -> None:
        self._db.add(MessageRecord(conversation_id=conversation.id, kind="event", event=event, **refs))
        conversation.updated_at = now


def cancel_meetings(repo: ConversationRepository, reservation_id: int) -> None:
    for meeting in repo.meetings([reservation_id]):
        if meeting.status in ("pending", "agreed"):
            meeting.status = "cancelled"
