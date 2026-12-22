"""Where uploaded product photos are stored: Cloudinary.

The rest of the backend only sees the small `ImageStorage` interface, so
tests replace Cloudinary with a fake and never need credentials or network.
"""

from __future__ import annotations

import logging
import re
from dataclasses import dataclass
from typing import Protocol

from app.core.config import Settings

logger = logging.getLogger("iterra.images")


@dataclass(frozen=True)
class StoredImage:
    """What the storage returns for one uploaded image."""

    secure_url: str
    public_id: str
    width: int
    height: int
    bytes: int
    format: str


class ImageStorageError(Exception):
    """The image service failed. The message is safe to log (no secrets)."""


class ImageStorageNotConfigured(ImageStorageError):
    """No Cloudinary credentials on this server."""


class ImageStorage(Protocol):
    def upload(self, data: bytes, *, public_id: str | None) -> StoredImage:
        """Stores one image. `public_id`, when given, makes a retry of the
        same photo return the image already stored instead of a copy."""
        ...

    def delete(self, public_id: str) -> None:
        """Deletes a stored image. Deleting one that is gone is not an error."""
        ...


# Formats accepted at upload (`allowed_formats`); an existing asset found
# by public id must be one of them too.
_ALLOWED_FORMATS = ("jpg", "png", "webp")


def _positive_int(value: object) -> int | None:
    """`value` if it is a JSON integer above 0, else None. Booleans (a
    subclass of int in Python), floats and numeric strings are refused."""
    if isinstance(value, int) and not isinstance(value, bool) and value > 0:
        return value
    return None


def _is_existing_flag(value: object) -> bool:
    """Cloudinary marks a skipped upload with `"existing": true`. Accept the
    JSON boolean and its string forms ("true", "True"), nothing else."""
    return value is True or (isinstance(value, str) and value.strip().lower() == "true")


class CloudinaryImageStorage:
    """Uploads with the official Cloudinary Python SDK (signed uploads: the
    API secret signs each request on this server and never leaves it).

    Retries of the same photo send the same `public_id` with
    `overwrite=False`. When that asset is already stored (the first upload
    succeeded but its answer was lost), Cloudinary does not store the new
    file and answers with `"existing": true` instead of a normal upload
    result; that answer is not trusted to describe the stored asset. The
    asset is then read with an authenticated Admin API call
    (`GET resources/image/upload/<public_id>`, signed with this account's
    key and secret, so only this account's assets can be returned) and its
    secure URL is checked before it is used. The stored photo is never
    overwritten and no URL is ever built or guessed here.
    """

    def __init__(self, settings: Settings) -> None:
        if not settings.cloudinary_configured:
            raise ImageStorageNotConfigured("Cloudinary credentials are not configured")
        self._cloud_name = settings.cloudinary_cloud_name.strip()
        self._api_key = settings.cloudinary_api_key.strip()
        self._api_secret = settings.cloudinary_api_secret
        self._folder = settings.cloudinary_folder.strip().strip("/")
        self._timeout = settings.cloudinary_timeout_seconds
        self._expected_prefix = settings.cloudinary_url_prefix or ""

    def _credentials(self) -> dict:
        # Passed per call instead of the SDK's global config, so nothing
        # else in the process can read them.
        return {
            "cloud_name": self._cloud_name,
            "api_key": self._api_key,
            "api_secret": self._api_secret.get_secret_value(),
        }

    def _expected_public_ids(self, photo_id: str) -> list[str]:
        """Public ids an upload of `photo_id` can have: `<folder>/<id>` (the
        `folder` option prefixes the public id) or, when the account's folder
        mode does not prefix it, the bare id. Most likely first."""
        return [f"{self._folder}/{photo_id}", photo_id] if self._folder else [photo_id]

    def upload(self, data: bytes, *, public_id: str | None) -> StoredImage:
        import cloudinary.exceptions
        import cloudinary.uploader

        options: dict = {
            **self._credentials(),
            "secure": True,
            "resource_type": "image",
            "folder": self._folder or None,
            "allowed_formats": ["jpg", "png", "webp"],
            "timeout": self._timeout,
        }
        if public_id:
            # Same photo id again (retry after a lost answer): Cloudinary
            # keeps the first image and returns it instead of storing a copy.
            options.update(public_id=public_id, overwrite=False, unique_filename=False)
        try:
            result = cloudinary.uploader.upload(data, **options)
        except cloudinary.exceptions.AlreadyExists:
            # Not the documented answer for overwrite=False, but if Cloudinary
            # ever refuses with 409 the asset is there: same recovery.
            if not public_id:
                raise ImageStorageError("Cloudinary refused the upload: asset already exists") from None
            logger.warning("Photo %s is already stored (409); reading the stored asset", public_id)
            return self._fetch_existing(public_id, None)
        except cloudinary.exceptions.Error as exc:
            # The SDK's message describes the refusal (e.g. "Invalid image
            # file"); it never contains the secret, but redact to be safe.
            raise ImageStorageError(f"Cloudinary refused the upload: {self._redact(str(exc))}") from None
        except Exception as exc:  # network errors, timeouts, bad answers
            raise ImageStorageError(f"Cloudinary could not be reached ({type(exc).__name__})") from None
        if not isinstance(result, dict):
            raise ImageStorageError("Cloudinary returned an unexpected answer")
        if _is_existing_flag(result.get("existing")):
            if not public_id:
                # Only an upload with our own public id can hit an existing asset.
                raise ImageStorageError("Cloudinary reported an existing asset for an upload without public id")
            logger.warning("Photo %s is already stored (existing=true); reading the stored asset", public_id)
            return self._fetch_existing(public_id, result.get("public_id"))
        expected = self._expected_public_ids(public_id) if public_id else None
        return self._to_stored(result, expected_public_ids=expected)

    def delete(self, public_id: str) -> None:
        import cloudinary.exceptions
        import cloudinary.uploader

        try:
            result = cloudinary.uploader.destroy(
                public_id,
                resource_type="image",
                type="upload",
                invalidate=True,
                timeout=self._timeout,
                **self._credentials(),
            )
        except cloudinary.exceptions.Error as exc:
            raise ImageStorageError(f"Cloudinary refused the deletion: {self._redact(str(exc))}") from None
        except Exception as exc:  # network errors, timeouts, bad answers
            raise ImageStorageError(f"Cloudinary could not be reached ({type(exc).__name__})") from None
        if not isinstance(result, dict) or result.get("result") not in ("ok", "not found"):
            raise ImageStorageError("Cloudinary did not confirm the deletion")

    def _fetch_existing(self, photo_id: str, reported_public_id: object) -> StoredImage:
        """Reads the asset already stored for `photo_id` with the Admin API
        and returns it after the same checks as a fresh upload, plus: it is
        an `image` of delivery type `upload`, and its public id is the one
        asked for. Raises ImageStorageError if it cannot be confirmed."""
        import cloudinary.api
        import cloudinary.exceptions

        candidates = self._expected_public_ids(photo_id)
        # The public id in the duplicate answer is used first, but only if
        # it is one this upload could have produced.
        if isinstance(reported_public_id, str) and reported_public_id in candidates:
            candidates.remove(reported_public_id)
            candidates.insert(0, reported_public_id)

        for candidate in candidates:
            try:
                asset = cloudinary.api.resource(
                    candidate,
                    resource_type="image",
                    type="upload",
                    timeout=self._timeout,
                    **self._credentials(),
                )
            except cloudinary.exceptions.NotFound:
                continue
            except cloudinary.exceptions.Error as exc:
                raise ImageStorageError(
                    f"Cloudinary could not confirm the stored photo: {self._redact(str(exc))}"
                ) from None
            except Exception as exc:  # network errors, timeouts, bad answers
                raise ImageStorageError(
                    f"Cloudinary could not be reached to confirm the stored photo ({type(exc).__name__})"
                ) from None
            if not isinstance(asset, dict):
                raise ImageStorageError("Cloudinary returned an unexpected answer for the stored photo")
            # Same checks as a fresh upload (type, format, size, id, URL).
            return self._to_stored(asset, expected_public_ids=[candidate])
        raise ImageStorageError("Cloudinary reported the photo as stored, but it was not found")

    def _to_stored(self, result: object, *, expected_public_ids: list[str] | None = None) -> StoredImage:
        """Checks a Cloudinary asset description (a normal upload result, or
        the Admin API resource read after a duplicate) and keeps what the
        API returns. Every field used must be present and well formed:

        - `resource_type` is "image" and `type` (delivery type) is "upload";
        - `format` is jpg, png or webp;
        - `width`, `height` and `bytes` are positive JSON integers (not
          strings, booleans or floats); nothing is defaulted to 0;
        - `public_id` is a non-empty string and, when the upload sent a
          photo id, one of the ids that upload can produce;
        - `version`, when present, is a positive integer and the URL has
          exactly `v<version>/`; when absent, the URL has no version segment;
        - `secure_url` is exactly this account's image delivery URL for this
          asset: `https://res.cloudinary.com/<cloud>/image/upload/
          [v<version>/]<public_id>.<format>`, with the same version and
          format as the fields. Anything else (http, another cloud, another
          asset, transformations, query strings) is refused.

        No URL is ever built here: the URL Cloudinary returned is only
        compared with what it must look like."""
        if not isinstance(result, dict):
            raise ImageStorageError("Cloudinary returned an unexpected answer")
        url = result.get("secure_url")
        public_id = result.get("public_id")
        if not isinstance(url, str) or not url.startswith(self._expected_prefix):
            raise ImageStorageError("Cloudinary returned no secure URL")
        if not isinstance(public_id, str) or not public_id:
            raise ImageStorageError("Cloudinary returned no public id")
        if expected_public_ids is not None and public_id not in expected_public_ids:
            raise ImageStorageError("Cloudinary returned another asset than the one uploaded")
        if result.get("resource_type") != "image" or result.get("type") != "upload":
            raise ImageStorageError("Cloudinary returned an asset that is not an uploaded image")
        fmt = result.get("format")
        if fmt not in _ALLOWED_FORMATS:
            raise ImageStorageError("Cloudinary returned an image in an unexpected format")
        width, height, size = (_positive_int(result.get(k)) for k in ("width", "height", "bytes"))
        if width is None or height is None or size is None:
            raise ImageStorageError("Cloudinary returned missing or invalid image dimensions or size")
        # With a `version` field the URL must carry exactly `v<version>/`;
        # without one it must carry no version segment at all.
        version_part = ""
        if "version" in result:
            version = _positive_int(result.get("version"))
            if version is None:
                raise ImageStorageError("Cloudinary returned an invalid version")
            version_part = rf"v{version}/"
        own_url = re.compile(re.escape(self._expected_prefix) + version_part + re.escape(public_id) + r"\." + re.escape(fmt))
        if not own_url.fullmatch(url):
            raise ImageStorageError("Cloudinary returned a URL that is not the asset's own")
        return StoredImage(secure_url=url, public_id=public_id, width=width, height=height, bytes=size, format=fmt)

    def _redact(self, text: str) -> str:
        secret = self._api_secret.get_secret_value()
        for value in (secret, self._api_key):
            if value:
                text = text.replace(value, "***")
        return text[:300]
