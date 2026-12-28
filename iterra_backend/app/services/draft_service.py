"""Listings somebody is still writing. Only their owner can reach them."""

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc
from app.core.errors import conflict
from app.models.draft import DraftRecord
from app.repositories.user_repository import UserRepository
from app.schemas.draft import DraftRead, DraftWrite

MAX_DRAFTS = 30


class DraftService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def of(self, owner_id: int) -> list[DraftRead]:
        rows = self._db.scalars(
            select(DraftRecord).where(DraftRecord.owner_id == owner_id).order_by(DraftRecord.edited_at.desc())
        )
        return [DraftRead.model_validate(r) for r in rows]

    def save(self, owner_id: int, draft_id: str, data: DraftWrite) -> DraftRead:
        UserRepository(self._db).lock(owner_id)  # two phones cannot both pass the limit
        row = self._db.get(DraftRecord, (owner_id, draft_id), populate_existing=True)
        content = data.content.model_dump(mode="json")
        if row is None:
            count = self._db.scalar(select(func.count()).select_from(DraftRecord).where(DraftRecord.owner_id == owner_id))
            if (count or 0) >= MAX_DRAFTS:
                self._db.rollback()
                raise conflict("too_many_drafts", f"At most {MAX_DRAFTS} drafts.")
            row = DraftRecord(owner_id=owner_id, id=draft_id, content=content, edited_at=data.edited_at)
            self._db.add(row)
        elif data.edited_at >= as_utc(row.edited_at):
            row.content = content
            row.edited_at = data.edited_at
        try:
            self._db.commit()
        except IntegrityError:  # the same draft sent twice at once (SQLite does not lock)
            self._db.rollback()
            return self.save(owner_id, draft_id, data)
        return DraftRead.model_validate(row)

    def delete(self, owner_id: int, draft_id: str) -> None:
        row = self._db.get(DraftRecord, (owner_id, draft_id))
        if row is not None:
            self._db.delete(row)
            self._db.commit()
