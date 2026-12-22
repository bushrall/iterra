"""Manual check with a REAL Cloudinary account (not run by pytest).

Checks that the backend's strict validation accepts a real normal upload
result, and shows what Cloudinary really answers when the same public id is uploaded
twice with overwrite=False, then runs the backend's own recovery on it.
Uses the credentials of iterra_backend/.env (ITERRA_CLOUDINARY_*). Stores
one 1x1 PNG in <folder>/probe_<random> and deletes it at the end (keep it
with --keep).

    cd iterra_backend
    python -m scripts.cloudinary_duplicate_probe

Nothing secret is printed: the answers are shown without the signature,
and the key and secret are redacted if they ever appear.
"""

from __future__ import annotations

import argparse
import json
import secrets
import struct
import sys
import zlib

import cloudinary.api
import cloudinary.uploader

from app.core.config import get_settings
from app.services.image_storage import CloudinaryImageStorage


def _png() -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"\x00\xff\x00\x00"))
        + chunk(b"IEND", b"")
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--keep", action="store_true", help="do not delete the test image")
    args = parser.parse_args()

    settings = get_settings()
    if not settings.cloudinary_configured:
        print("Set ITERRA_CLOUDINARY_CLOUD_NAME, _API_KEY and _API_SECRET in .env first.")
        return 2
    secret = settings.cloudinary_api_secret.get_secret_value()
    creds = dict(cloud_name=settings.cloudinary_cloud_name.strip(), api_key=settings.cloudinary_api_key.strip(), api_secret=secret)

    def show(title: str, answer: object) -> None:
        text = json.dumps(answer, indent=2, sort_keys=True, default=str)
        for value in (secret, creds["api_key"]):
            text = text.replace(value, "***")
        print(f"\n== {title}\n{text}")

    photo_id = f"probe_{secrets.token_hex(6)}"
    folder = settings.cloudinary_folder.strip().strip("/")
    options = dict(creds, secure=True, resource_type="image", folder=folder or None, public_id=photo_id,
                   overwrite=False, unique_filename=False, allowed_formats=["jpg", "png", "webp"])
    data = _png()

    first = cloudinary.uploader.upload(data, **options)
    show("1. first upload (raw SDK answer)", dict(first))
    second = cloudinary.uploader.upload(data, **options)
    show("2. same public id again, overwrite=False (raw SDK answer)", dict(second))

    storage = CloudinaryImageStorage(settings)
    # The backend's strict check of a NORMAL upload result (new public id).
    normal_id = f"{photo_id}n"
    normal = storage.upload(data, public_id=normal_id)
    show("0. backend CloudinaryImageStorage.upload, new public id (strict validation passed)", normal.__dict__)
    recovered = storage.upload(data, public_id=photo_id)
    show("3. backend CloudinaryImageStorage.upload, same public id", recovered.__dict__)

    ok = recovered.secure_url == first["secure_url"] and recovered.public_id == first["public_id"]
    after = cloudinary.api.resource(first["public_id"], resource_type="image", type="upload", **creds)
    unchanged = after.get("version") == first.get("version")
    print(f"\nexisting flag on answer 2: {second.get('existing')!r}")
    print(f"secure_url in answer 2:    {'secure_url' in second}")
    print(f"recovered URL == first URL: {ok}")
    print(f"asset version unchanged:    {unchanged}  (not overwritten)")

    if not args.keep:
        for pid in (first["public_id"], normal.public_id):
            cloudinary.uploader.destroy(pid, resource_type="image", invalidate=True, **creds)
            print(f"deleted {pid}")
    return 0 if ok and unchanged else 1


if __name__ == "__main__":
    sys.exit(main())
