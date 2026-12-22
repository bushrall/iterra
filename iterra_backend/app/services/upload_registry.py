"""Who uploaded which photo, and whether something still uses it."""

from collections.abc import Iterable

from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.errors import conflict, invalid
from app.models.social import UploadRecord
from app.services.image_storage import StoredImage


class UploadRegistry:
    def __init__(self, db: Session, image_url_prefix: str | None = None) -> None:
        self._db = db
        # With Cloudinary configured, only images of this account are accepted.
        self._prefix = image_url_prefix

    def check_ids_available(self, public_ids: Iterable[str], owner_id: int) -> None:
        """Refuses a photo id somebody else already used."""
        # The storage prefixes the folder: compare the last segment as well.
        for public_id in public_ids:
            taken = self._db.scalar(
                select(UploadRecord.owner_id).where(
                    (UploadRecord.public_id == public_id) | UploadRecord.public_id.endswith(f"/{public_id}", autoescape=True)
                )
            )
            if taken is not None and taken != owner_id:
                raise conflict("photo_id_taken", "This photo id is already used.")

    def record(self, images: Iterable[StoredImage], owner_id: int) -> None:
        for image in images:
            row = self._db.get(UploadRecord, image.public_id)
            if row is None:
                self._db.add(UploadRecord(public_id=image.public_id, secure_url=image.secure_url, owner_id=owner_id))
            else:
                # A retry, or the same photo sent again after a clean-up.
                row.secure_url = image.secure_url
                if row.deleted_at is not None:
                    row.deleted_at = None
                    row.unused_since = utcnow()
        self._db.commit()

    def claim(self, urls: list[str], owner_id: int) -> None:
        """Checks that `owner_id` may use these photos and marks them as used.
        The caller commits."""
        if any(not u.startswith("https://") for u in urls) or (
            self._prefix and any(not u.startswith(self._prefix) for u in urls)
        ):
            raise invalid("invalid_photo", "Use photos uploaded through /uploads/images.")
        rows = self._db.scalars(select(UploadRecord).where(UploadRecord.secure_url.in_(urls))).all()
        for row in rows:
            if row.owner_id != owner_id:
                raise invalid("invalid_photo", "This photo belongs to somebody else.")
            if row.deleted_at is not None:
                raise conflict("photo_expired", "This photo was removed after staying unused. Upload it again.")
            row.unused_since = None

    def release(self, urls: list[str]) -> None:
        """Marks photos as unused: the clean-up may delete them later."""
        if urls:
            self._db.execute(update(UploadRecord).where(UploadRecord.secure_url.in_(urls)).values(unused_since=utcnow()))
