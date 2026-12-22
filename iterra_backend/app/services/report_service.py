"""Reports sent to the moderators."""

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import not_found
from app.models.listing import ListingRecord
from app.models.social import ReportRecord
from app.models.user import UserRecord
from app.schemas.social import ReportCreate, ReportRead


class ReportService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def create(self, reporter_id: int, data: ReportCreate) -> ReportRead:
        if data.listing_id is not None and self._db.get(ListingRecord, data.listing_id) is None:
            raise not_found("Listing")
        if data.user_id is not None and self._db.get(UserRecord, data.user_id) is None:
            raise not_found("User")
        record = ReportRecord(reporter_id=reporter_id, **data.model_dump())
        self._db.add(record)
        self._db.commit()
        return ReportRead.model_validate(record)

    def of(self, reporter_id: int) -> list[ReportRead]:
        rows = self._db.scalars(
            select(ReportRecord).where(ReportRecord.reporter_id == reporter_id).order_by(ReportRecord.id.desc())
        )
        return [ReportRead.model_validate(r) for r in rows]
