"""Deletes what nobody needs any more: ended sessions, read push rows of the
chat, and photos that were uploaded but never used."""

import logging
from collections.abc import Callable
from datetime import timedelta

from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.models.conversation import MessageRecord
from app.models.email_code import EmailCodeRecord
from app.models.listing import ListingRecord
from app.models.notification import NotificationRecord
from app.models.social import UploadRecord
from app.models.taste import InterestRecord, SearchRecord
from app.models.user import AuthSessionRecord, UserRecord
from app.services.image_storage import ImageStorage, ImageStorageError

logger = logging.getLogger("iterra.cleanup")

NOTIFICATION_AGE = timedelta(days=90)
CHAT_PUSH_AGE = timedelta(days=7)
INTEREST_AGE = timedelta(days=180)
# Long enough for the limit on codes per hour.
CODE_AGE = timedelta(days=1)
PHOTOS_PER_RUN = 20


class CleanupService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def forget_old_rows(self) -> None:
        now = utcnow()
        self._db.execute(delete(AuthSessionRecord).where(AuthSessionRecord.expires_at <= now))
        self._db.execute(delete(EmailCodeRecord).where(EmailCodeRecord.created_at < now - CODE_AGE))
        self._db.execute(
            delete(NotificationRecord).where(
                NotificationRecord.kind == "message", NotificationRecord.created_at < now - CHAT_PUSH_AGE
            )
        )
        self._db.execute(delete(NotificationRecord).where(NotificationRecord.created_at < now - NOTIFICATION_AGE))
        # Too old to say what somebody likes now.
        self._db.execute(
            delete(InterestRecord).where(
                func.coalesce(InterestRecord.last_viewed_at, InterestRecord.last_shown_at) < now - INTEREST_AGE
            )
        )
        self._db.execute(delete(SearchRecord).where(SearchRecord.created_at < now - INTEREST_AGE))
        self._db.commit()

    def delete_unused_photos(self, storage: Callable[[], ImageStorage], *, days: int) -> int:
        """Deletes from Cloudinary the photos unused for `days` days. The row
        stays, marked, so that an old draft gets a clear answer and can send
        the photo again. A failure leaves the photo for the next run."""
        limit = utcnow() - timedelta(days=days)
        rows = list(
            self._db.scalars(
                select(UploadRecord)
                .where(UploadRecord.unused_since < limit, UploadRecord.deleted_at.is_(None))
                .order_by(UploadRecord.unused_since)
                .limit(PHOTOS_PER_RUN)
            )
        )
        deleted = 0
        for row in rows:
            if self._still_used(row):
                row.unused_since = None
                self._db.commit()
                continue
            # Marked first: once the photo is gone, nobody may claim it again.
            row.deleted_at = utcnow()
            self._db.commit()
            try:
                storage().delete(row.public_id)
                deleted += 1
            except ImageStorageError as exc:
                logger.warning("Unused photo not deleted: %s", exc)
                row.deleted_at = None
                self._db.commit()
                break  # Cloudinary has a problem: try again at the next run
        return deleted

    def _still_used(self, row: UploadRecord) -> bool:
        """One photo can be used twice (a listing and a profile, say):
        releasing it in one place must not delete it from the other."""
        url = row.secure_url
        if self._db.scalar(select(UserRecord.id).where(UserRecord.avatar_url == url).limit(1)):
            return True
        if self._db.scalar(select(MessageRecord.id).where(MessageRecord.image_url == url).limit(1)):
            return True
        listings = self._db.scalars(
            select(ListingRecord.image_refs).where(
                ListingRecord.owner_id == row.owner_id, ListingRecord.status != "removed"
            )
        )
        return any(url in refs for refs in listings)
