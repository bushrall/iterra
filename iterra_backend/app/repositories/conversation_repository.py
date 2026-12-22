"""Database access for conversations and the deals inside them."""

from collections.abc import Iterable

from sqlalchemy import exists, func, or_, select
from sqlalchemy.orm import Session

from app.models.conversation import ConversationRecord, MessageRecord
from app.models.deal import HandoverRecord, MeetingRecord, OfferRecord, ReservationRecord, ReviewRecord
from app.models.listing import ListingRecord


class ConversationRepository:
    def __init__(self, db: Session) -> None:
        self._db = db

    # ---- Conversations ----
    def by_id(self, conversation_id: int) -> ConversationRecord | None:
        return self._db.get(ConversationRecord, conversation_id)

    def of_buyer(self, listing_id: int, buyer_id: int) -> ConversationRecord | None:
        return self._db.scalar(
            select(ConversationRecord).where(
                ConversationRecord.listing_id == listing_id, ConversationRecord.buyer_id == buyer_id
            )
        )

    def of_user(self, user_id: int) -> list[ConversationRecord]:
        """Conversations with at least one message, most recent first."""
        return list(
            self._db.scalars(
                select(ConversationRecord)
                .where(
                    or_(ConversationRecord.buyer_id == user_id, ConversationRecord.seller_id == user_id),
                    exists().where(MessageRecord.conversation_id == ConversationRecord.id),
                )
                .order_by(ConversationRecord.updated_at.desc(), ConversationRecord.id.desc())
            )
        )

    def of_listing(self, listing_id: int) -> list[ConversationRecord]:
        return list(
            self._db.scalars(
                select(ConversationRecord)
                .where(ConversationRecord.listing_id == listing_id)
                .order_by(ConversationRecord.id)
            )
        )

    def lock_listing(self, listing_id: int) -> ListingRecord:
        """Every change of a deal locks the item first and the conversation
        second. Two people acting on the same item therefore wait for each
        other, and never deadlock. (SQLite has one writer at a time anyway.)

        `key_share` asks PostgreSQL for FOR NO KEY UPDATE: a plain FOR UPDATE
        would also block, and deadlock with, any insert that merely refers to
        the item, such as a chat message's notification."""
        return self._db.scalars(
            select(ListingRecord)
            .where(ListingRecord.id == listing_id)
            .with_for_update(key_share=True)
            .execution_options(populate_existing=True)
        ).one()

    def lock_conversation(self, conversation_id: int) -> ConversationRecord:
        return self._db.scalars(
            select(ConversationRecord)
            .where(ConversationRecord.id == conversation_id)
            .with_for_update(key_share=True)
            .execution_options(populate_existing=True)
        ).one()

    # ---- Messages ----
    def messages(
        self, conversation_id: int, *, after_id: int | None = None, before_id: int | None = None, limit: int = 100
    ) -> tuple[list[MessageRecord], bool]:
        """Oldest first, and whether older ones exist. `after_id` returns
        everything newer; otherwise the latest `limit` (before `before_id`)."""
        query = select(MessageRecord).where(MessageRecord.conversation_id == conversation_id)
        if after_id is not None:
            return list(self._db.scalars(query.where(MessageRecord.id > after_id).order_by(MessageRecord.id))), False
        if before_id is not None:
            query = query.where(MessageRecord.id < before_id)
        rows = list(self._db.scalars(query.order_by(MessageRecord.id.desc()).limit(limit + 1)))
        return rows[:limit][::-1], len(rows) > limit

    def message_by_client_id(self, conversation_id: int, sender_id: int, client_id: str) -> MessageRecord | None:
        return self._db.scalar(
            select(MessageRecord).where(
                MessageRecord.conversation_id == conversation_id,
                MessageRecord.sender_id == sender_id,
                MessageRecord.client_id == client_id,
            )
        )

    def last_messages(self, conversation_ids: Iterable[int]) -> dict[int, MessageRecord]:
        last = (
            select(func.max(MessageRecord.id))
            .where(MessageRecord.conversation_id.in_(list(conversation_ids)))
            .group_by(MessageRecord.conversation_id)
        )
        return {m.conversation_id: m for m in self._db.scalars(select(MessageRecord).where(MessageRecord.id.in_(last)))}

    def unread_counts(self, conversation_ids: Iterable[int], user_id: int) -> dict[int, int]:
        rows = self._db.execute(
            select(MessageRecord.conversation_id, func.count())
            .join(ConversationRecord, ConversationRecord.id == MessageRecord.conversation_id)
            .where(
                MessageRecord.conversation_id.in_(list(conversation_ids)),
                or_(MessageRecord.sender_id.is_(None), MessageRecord.sender_id != user_id),
                or_(
                    (ConversationRecord.buyer_id == user_id) & (MessageRecord.id > ConversationRecord.buyer_read_id),
                    (ConversationRecord.seller_id == user_id) & (MessageRecord.id > ConversationRecord.seller_read_id),
                ),
            )
            .group_by(MessageRecord.conversation_id)
        )
        return {row[0]: row[1] for row in rows}

    # ---- Deals ----
    def offers(self, conversation_ids: Iterable[int]) -> list[OfferRecord]:
        return list(
            self._db.scalars(
                select(OfferRecord).where(OfferRecord.conversation_id.in_(list(conversation_ids))).order_by(OfferRecord.id)
            )
        )

    def pending_offer(self, conversation_id: int) -> OfferRecord | None:
        return self._db.scalar(
            select(OfferRecord).where(OfferRecord.conversation_id == conversation_id, OfferRecord.status == "pending")
        )

    def accepted_offer(self, conversation_id: int) -> OfferRecord | None:
        return self._db.scalar(
            select(OfferRecord)
            .where(OfferRecord.conversation_id == conversation_id, OfferRecord.status == "accepted")
            .order_by(OfferRecord.closed_at.desc(), OfferRecord.id.desc())
            .limit(1)
        )

    def reservations(self, conversation_ids: Iterable[int]) -> list[ReservationRecord]:
        return list(
            self._db.scalars(
                select(ReservationRecord)
                .where(ReservationRecord.conversation_id.in_(list(conversation_ids)))
                .order_by(ReservationRecord.id)
            )
        )

    def active_reservation(self, listing_id: int) -> ReservationRecord | None:
        return self._db.scalar(
            select(ReservationRecord).where(
                ReservationRecord.listing_id == listing_id, ReservationRecord.status == "active"
            )
        )

    def reservations_of_buyer(self, buyer_id: int) -> list[ReservationRecord]:
        return list(
            self._db.scalars(
                select(ReservationRecord)
                .where(ReservationRecord.buyer_id == buyer_id)
                .order_by(ReservationRecord.id.desc())
                .limit(100)
            )
        )

    def meetings(self, reservation_ids: Iterable[int]) -> list[MeetingRecord]:
        return list(
            self._db.scalars(
                select(MeetingRecord).where(MeetingRecord.reservation_id.in_(list(reservation_ids))).order_by(MeetingRecord.id)
            )
        )

    def handovers(self, reservation_ids: Iterable[int]) -> dict[int, HandoverRecord]:
        rows = self._db.scalars(select(HandoverRecord).where(HandoverRecord.reservation_id.in_(list(reservation_ids))))
        return {h.reservation_id: h for h in rows}

    def completed_handovers_of(self, user_id: int) -> list[HandoverRecord]:
        return list(
            self._db.scalars(
                select(HandoverRecord)
                .where(
                    HandoverRecord.completed_at.is_not(None),
                    or_(HandoverRecord.buyer_id == user_id, HandoverRecord.seller_id == user_id),
                )
                .order_by(HandoverRecord.completed_at.desc(), HandoverRecord.id.desc())
            )
        )

    def reviewed_handovers(self, handover_ids: Iterable[int], author_id: int) -> set[int]:
        return set(
            self._db.scalars(
                select(ReviewRecord.handover_id).where(
                    ReviewRecord.handover_id.in_(list(handover_ids)), ReviewRecord.author_id == author_id
                )
            )
        )

    def reviews_about(self, user_id: int) -> list[tuple[ReviewRecord, str]]:
        rows = self._db.execute(
            select(ReviewRecord, ListingRecord.title)
            .join(HandoverRecord, HandoverRecord.id == ReviewRecord.handover_id)
            .join(ListingRecord, ListingRecord.id == HandoverRecord.listing_id)
            .where(ReviewRecord.subject_id == user_id)
            .order_by(ReviewRecord.id.desc())
        )
        return [(r[0], r[1]) for r in rows]
