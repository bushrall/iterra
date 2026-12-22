"""HTTP route for product photo uploads (stored on Cloudinary)."""

from __future__ import annotations

import logging
from functools import lru_cache
from typing import Annotated

from fastapi.concurrency import run_in_threadpool
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status

from app.core.config import Settings, get_settings
from app.core.deps import CallerDep, DbDep
from app.core.rate_limit import RateLimiter
from app.schemas.upload import UploadedImage, UploadResult
from app.services.image_storage import (
    CloudinaryImageStorage,
    ImageStorage,
    ImageStorageError,
    ImageStorageNotConfigured,
)
from app.services.image_upload_service import ImageUploadService, IncomingImage, UploadRejected
from app.services.upload_registry import UploadRegistry

logger = logging.getLogger("iterra.uploads")

router = APIRouter(prefix="/uploads", tags=["uploads"])

NOT_CONFIGURED = "Image upload is not configured on this server."
STORAGE_FAILED = "The image service failed. Try again later."
TOO_MANY = "Too many uploads from this account. Try again later."


def get_image_storage(settings: Annotated[Settings, Depends(get_settings)]) -> ImageStorage:
    """The real Cloudinary storage. Tests override this dependency."""
    try:
        return CloudinaryImageStorage(settings)
    except ImageStorageNotConfigured:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, NOT_CONFIGURED) from None


@lru_cache
def _shared_rate_limiter(limit: int, window: int) -> RateLimiter:
    return RateLimiter(limit, window)


def get_upload_rate_limiter(settings: Annotated[Settings, Depends(get_settings)]) -> RateLimiter:
    return _shared_rate_limiter(settings.upload_rate_limit, settings.upload_rate_window_seconds)


async def _read_bounded(file: UploadFile, limit: int) -> bytes:
    """Reads at most limit + 1 bytes: enough to tell that a file is too big
    without loading a huge one into memory."""
    data = await file.read(limit + 1)
    await file.close()
    return data


@router.post(
    "/images",
    response_model=UploadResult,
    status_code=status.HTTP_201_CREATED,
    summary="Upload product photos",
    description=(
        "Stores 1 to `ITERRA_UPLOAD_MAX_FILES` JPEG, PNG or WebP images on Cloudinary and returns "
        "their secure HTTPS URLs, to send in a listing's `image_refs`. Optional `photo_ids` (one per "
        "file, same order) make a retried upload return the image already stored. Needs a signed-in "
        "account; each account has its own upload limit."
    ),
    responses={
        401: {"description": "Not signed in"},
        413: {"description": "An image is too large"},
        415: {"description": "A file is not a JPEG, PNG or WebP image"},
        422: {"description": "No file, too many files, or a bad photo id"},
        429: {"description": "Too many uploads from this client"},
        502: {"description": "Cloudinary failed"},
        503: {"description": "Uploads are not configured on this server"},
    },
)
async def upload_images(
    caller: CallerDep,
    db: DbDep,
    files: Annotated[list[UploadFile], File(description="The images, field name `files`.")],
    settings: Annotated[Settings, Depends(get_settings)],
    storage: Annotated[ImageStorage, Depends(get_image_storage)],
    limiter: Annotated[RateLimiter, Depends(get_upload_rate_limiter)],
    photo_ids: Annotated[list[str] | None, Form(description="Optional, one per file.")] = None,
) -> UploadResult:
    if photo_ids is not None and len(photo_ids) != len(files):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Send one photo id per file, or none.")
    if len(files) > settings.upload_max_files:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT, f"At most {settings.upload_max_files} images per request."
        )
    images = [
        IncomingImage(
            filename=f.filename or "",
            data=await _read_bounded(f, settings.upload_max_image_bytes),
            photo_id=photo_ids[n] if photo_ids else None,
        )
        for n, f in enumerate(files)
    ]
    service = ImageUploadService(
        storage, max_image_bytes=settings.upload_max_image_bytes, max_files=settings.upload_max_files
    )
    try:
        service.validate(images)
    except UploadRejected as e:
        raise HTTPException(e.status_code, e.message) from None
    registry = UploadRegistry(db)
    await run_in_threadpool(registry.check_ids_available, [i.photo_id for i in images if i.photo_id], caller.id)
    if not limiter.try_acquire(f"user:{caller.id}", len(images)):
        raise HTTPException(status.HTTP_429_TOO_MANY_REQUESTS, TOO_MANY)
    try:
        # The SDK call blocks: run it off the event loop.
        stored = await run_in_threadpool(service.upload, images)
    except UploadRejected as e:
        raise HTTPException(e.status_code, e.message) from None
    except ImageStorageError as e:
        # The message is already free of credentials; the client gets a
        # generic text only.
        logger.warning("Image upload failed: %s", e)
        raise HTTPException(status.HTTP_502_BAD_GATEWAY, STORAGE_FAILED) from None
    await run_in_threadpool(registry.record, stored, caller.id)
    return UploadResult(items=[UploadedImage(**vars(s)) for s in stored])
