"""Reports sent to the moderators. A report never punishes anybody by itself:
decisions are taken in ModerationService."""

from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.clock import iso, utcnow
from app.core.errors import ApiError, invalid, not_found
from app.models.conversation import ConversationRecord, MessageRecord
from app.models.listing import ListingRecord
from app.models.social import ReportRecord
from app.models.user import UserRecord
from app.repositories.user_repository import UserRepository
from app.schemas.social import ReportCreate, ReportRead, ReportSent

OPEN = ("received", "submitted", "under_review", "action_required")
MAX_PER_DAY = 20
EVIDENCE_MESSAGES = 30


class ReportService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def create(self, reporter_id: int, data: ReportCreate) -> ReportSent:
        listing = self._db.get(ListingRecord, data.listing_id) if data.listing_id is not None else None
        if data.listing_id is not None and listing is None:
            raise not_found("Listing")
        person = self._db.get(UserRecord, data.user_id) if data.user_id is not None else None
        if data.user_id is not None and person is None:
            raise not_found("User")
        if data.user_id == reporter_id or (listing is not None and listing.owner_id == reporter_id):
            raise invalid("own_report", "You cannot report yourself or your own item.")
        conversation = self._conversation(reporter_id, data.conversation_id)

        UserRepository(self._db).lock(reporter_id)  # a double tap is one report
        same = self._db.scalar(
            select(ReportRecord)
            .where(
                ReportRecord.reporter_id == reporter_id,
                ReportRecord.target == data.target,
                ReportRecord.listing_id.is_not_distinct_from(data.listing_id),
                ReportRecord.user_id.is_not_distinct_from(data.user_id),
                ReportRecord.status.in_(OPEN),
            )
            .limit(1)
        )
        if same is not None:
            self._db.rollback()
            return ReportSent.model_validate(same).model_copy(update={"already_reported": True})
        today = self._db.scalar(
            select(func.count())
            .select_from(ReportRecord)
            .where(ReportRecord.reporter_id == reporter_id, ReportRecord.created_at > utcnow() - timedelta(days=1))
        )
        if (today or 0) >= MAX_PER_DAY:
            self._db.rollback()
            raise ApiError(429, "too_many_reports", "Too many reports today.")
        if person is None and listing is not None and listing.owner_id is not None:
            person = self._db.get(UserRecord, listing.owner_id)
        record = ReportRecord(
            reporter_id=reporter_id, evidence=self._evidence(listing, person, conversation), **data.model_dump()
        )
        self._db.add(record)
        self._db.commit()
        return ReportSent.model_validate(record)

    def _conversation(self, reporter_id: int, conversation_id: int | None) -> ConversationRecord | None:
        if conversation_id is None:
            return None
        found = self._db.get(ConversationRecord, conversation_id)
        if found is None or reporter_id not in (found.buyer_id, found.seller_id):
            raise not_found("Conversation")
        return found

    def _evidence(
        self, listing: ListingRecord | None, person: UserRecord | None, conversation: ConversationRecord | None
    ) -> dict:
        evidence: dict = {}
        if listing is not None:
            evidence["listing"] = {
                "title": listing.title,
                "description": listing.description,
                "price": listing.price,
                "image_refs": list(listing.image_refs),
            }
        if person is not None:
            evidence["person"] = {
                "username": person.username,
                "display_name": person.display_name,
                "bio": person.bio,
                "avatar_url": person.avatar_url,
            }
        if conversation is not None:
            rows = self._db.scalars(
                select(MessageRecord)
                .where(
                    MessageRecord.conversation_id == conversation.id,
                    MessageRecord.kind.in_(("text", "photo")),
                    MessageRecord.deleted_at.is_(None),
                )
                .order_by(MessageRecord.id.desc())
                .limit(EVIDENCE_MESSAGES)
            )
            evidence["messages"] = [
                {"sender_id": m.sender_id, "body": m.body, "image_url": m.image_url, "created_at": iso(m.created_at)}
                for m in reversed(rows.all())
            ]
        return evidence

    def of(self, reporter_id: int) -> list[ReportRead]:
        rows = self._db.scalars(
            select(ReportRecord).where(ReportRecord.reporter_id == reporter_id).order_by(ReportRecord.id.desc())
        )
        return [ReportRead.model_validate(r) for r in rows]
