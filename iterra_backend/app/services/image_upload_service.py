"""Business rules of product photo uploads: what is accepted, then storage."""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.services.image_storage import ImageStorage, StoredImage

# Formats the app produces (image_picker re-encodes to JPEG; PNG and WebP
# are accepted too). Detected from the file's first bytes, not from its
# name or the Content-Type sent by the client, which anyone can fake.
_SIGNATURES: tuple[tuple[str, str], ...] = (
    ("jpeg", "image/jpeg"),
    ("png", "image/png"),
    ("webp", "image/webp"),
)

# A photo id chosen by the app (letters, digits, - and _). Used as the
# Cloudinary public id so a retried upload does not store a second copy.
PHOTO_ID_PATTERN = re.compile(r"^[A-Za-z0-9_-]{8,64}$")


def sniff_image_type(head: bytes) -> str | None:
    """'jpeg', 'png' or 'webp' from the first bytes of a file, else None."""
    if head.startswith(b"\xff\xd8\xff"):
        return "jpeg"
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if len(head) >= 12 and head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "webp"
    return None


@dataclass(frozen=True)
class IncomingImage:
    filename: str
    data: bytes
    photo_id: str | None = None


class UploadRejected(Exception):
    """The request breaks an upload rule. Maps to an HTTP 4xx answer."""

    def __init__(self, status_code: int, message: str) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.message = message


class ImageUploadService:
    def __init__(self, storage: ImageStorage, *, max_image_bytes: int, max_files: int) -> None:
        self._storage = storage
        self._max_image_bytes = max_image_bytes
        self._max_files = max_files

    def validate(self, images: list[IncomingImage]) -> None:
        """Checks every image before anything is sent to Cloudinary, so a
        bad file in the batch means nothing is stored."""
        if not images:
            raise UploadRejected(422, "Send at least one image in the 'files' field.")
        if len(images) > self._max_files:
            raise UploadRejected(422, f"At most {self._max_files} images per request.")
        seen_ids: set[str] = set()
        for n, image in enumerate(images, start=1):
            if not image.data:
                raise UploadRejected(422, f"Image {n} is empty.")
            if len(image.data) > self._max_image_bytes:
                raise UploadRejected(
                    413, f"Image {n} is larger than {self._max_image_bytes // (1024 * 1024)} MB."
                )
            if sniff_image_type(image.data[:16]) is None:
                raise UploadRejected(415, f"Image {n} is not a JPEG, PNG or WebP file.")
            if image.photo_id is not None:
                if not PHOTO_ID_PATTERN.fullmatch(image.photo_id):
                    raise UploadRejected(422, f"Photo id {n} must be 8 to 64 letters, digits, '-' or '_'.")
                if image.photo_id in seen_ids:
                    raise UploadRejected(422, "Photo ids must be different.")
                seen_ids.add(image.photo_id)

    def upload(self, images: list[IncomingImage]) -> list[StoredImage]:
        """Validates, then stores the images in order. Raises UploadRejected
        or ImageStorageError."""
        self.validate(images)
        return [self._storage.upload(i.data, public_id=i.photo_id) for i in images]
