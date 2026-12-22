"""POST /uploads/images and listings with image URLs. Cloudinary is never
called: the storage is a fake, or the SDK function is patched."""

import logging
import struct
import zlib

import pytest
from pydantic import SecretStr

from app.core.config import Settings, get_settings
from app.core.rate_limit import RateLimiter
from app.routers.uploads import get_image_storage, get_upload_rate_limiter
from app.services.image_storage import CloudinaryImageStorage, ImageStorageError, StoredImage
from app.services.image_upload_service import sniff_image_type

CLOUD = "demo-cloud"
PREFIX = f"https://res.cloudinary.com/{CLOUD}/image/upload/"
SECRET = "s3cr3t-API-secret-value"
API_KEY = "123456789012345"

JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01" + b"\x00" * 200
WEBP = b"RIFF\x24\x00\x00\x00WEBPVP8 " + b"\x00" * 40


def png_bytes() -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    raw = b"\x00\xff\x00\x00"
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


class FakeStorage:
    """Records uploads; returns Cloudinary-shaped results. A public id
    already stored returns the same image: this is the contract of
    `ImageStorage.upload`, not Cloudinary's wire answer. How the real
    `CloudinaryImageStorage` meets it when Cloudinary answers
    `"existing": true` is tested in test_cloudinary_duplicate.py."""

    def __init__(self, fail: bool = False) -> None:
        self.fail = fail
        self.calls: list[tuple[bytes, str | None]] = []
        self._by_id: dict[str, StoredImage] = {}

    def upload(self, data: bytes, *, public_id: str | None) -> StoredImage:
        self.calls.append((data, public_id))
        if self.fail:
            raise ImageStorageError("Cloudinary could not be reached (TimeoutError)")
        if public_id and public_id in self._by_id:
            return self._by_id[public_id]
        pid = f"iterra/listings/{public_id or f'auto{len(self.calls)}'}"
        img = StoredImage(f"{PREFIX}v1/{pid}.jpg", pid, 800, 600, len(data), "jpg")
        if public_id:
            self._by_id[public_id] = img
        return img


def settings(**overrides) -> Settings:
    base = dict(
        cloudinary_cloud_name=CLOUD,
        cloudinary_api_key=API_KEY,
        cloudinary_api_secret=SecretStr(SECRET),
        upload_max_image_bytes=64 * 1024,
        upload_max_files=8,
        upload_rate_limit=0,
    )
    base.update(overrides)
    return Settings(_env_file=None, **base)


@pytest.fixture
def storage():
    return FakeStorage()


@pytest.fixture
def upload_client(client, storage):
    s = settings()
    client.app.dependency_overrides[get_settings] = lambda: s
    client.app.dependency_overrides[get_image_storage] = lambda: storage
    client.app.dependency_overrides[get_upload_rate_limiter] = lambda: RateLimiter(0, 60)
    return client


def files(*blobs: bytes, name: str = "photo.jpg", mime: str = "image/jpeg"):
    return [("files", (f"{n}-{name}", b, mime)) for n, b in enumerate(blobs)]


# ---- validation -----------------------------------------------------------


def test_sniffs_jpeg_png_webp_and_rejects_others():
    assert sniff_image_type(JPEG[:16]) == "jpeg"
    assert sniff_image_type(png_bytes()[:16]) == "png"
    assert sniff_image_type(WEBP[:16]) == "webp"
    assert sniff_image_type(b"GIF89a....") is None
    assert sniff_image_type(b"%PDF-1.7") is None
    assert sniff_image_type(b"") is None


def test_upload_returns_secure_urls_in_order(upload_client, storage):
    r = upload_client.post("/uploads/images", files=files(JPEG, png_bytes(), WEBP))
    assert r.status_code == 201
    items = r.json()["items"]
    assert len(items) == 3
    for item in items:
        assert item["secure_url"].startswith(PREFIX)
        assert item["public_id"].startswith("iterra/listings/")
        assert set(item) == {"secure_url", "public_id", "width", "height", "bytes", "format"}
    assert [c[0] for c in storage.calls] == [JPEG, png_bytes(), WEBP]


def test_type_is_checked_from_content_not_name_or_mime(upload_client, storage):
    fake_jpeg = [("files", ("holiday.jpg", b"MZ\x90\x00 this is an exe", "image/jpeg"))]
    r = upload_client.post("/uploads/images", files=fake_jpeg)
    assert r.status_code == 415
    assert "JPEG, PNG or WebP" in r.json()["detail"]
    gif = [("files", ("a.gif", b"GIF89a" + b"\x00" * 50, "image/gif"))]
    assert upload_client.post("/uploads/images", files=gif).status_code == 415
    assert storage.calls == []


def test_oversized_image_is_rejected_and_nothing_is_stored(upload_client, storage):
    big = JPEG + b"\x00" * (64 * 1024)
    r = upload_client.post("/uploads/images", files=files(JPEG, big))
    assert r.status_code == 413
    assert "Image 2" in r.json()["detail"]
    assert storage.calls == []  # the valid first image was not stored either


def test_empty_file_is_rejected(upload_client, storage):
    assert upload_client.post("/uploads/images", files=files(b"")).status_code == 422
    assert storage.calls == []


def test_too_many_files_is_rejected(upload_client, storage):
    r = upload_client.post("/uploads/images", files=files(*([JPEG] * 9)))
    assert r.status_code == 422
    assert storage.calls == []


def test_request_without_files_is_rejected(upload_client):
    assert upload_client.post("/uploads/images", data={"x": "1"}).status_code == 422


def test_photo_ids_make_a_retry_return_the_same_image(upload_client, storage):
    first = upload_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": ["ph_0123456789abcdef"]})
    again = upload_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": ["ph_0123456789abcdef"]})
    assert first.status_code == again.status_code == 201
    assert first.json()["items"][0]["secure_url"] == again.json()["items"][0]["secure_url"]
    assert [pid for _, pid in storage.calls] == ["ph_0123456789abcdef"] * 2


@pytest.mark.parametrize("bad", ["short", "has space here", "../../etc/passwd", "x" * 65])
def test_bad_photo_ids_are_rejected(upload_client, storage, bad):
    r = upload_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": [bad]})
    assert r.status_code == 422
    assert storage.calls == []


def test_photo_ids_must_match_the_files(upload_client):
    r = upload_client.post("/uploads/images", files=files(JPEG, JPEG), data={"photo_ids": ["ph_0123456789abcdef"]})
    assert r.status_code == 422


def test_rate_limit_answers_429(client, storage):
    s = settings()
    limiter = RateLimiter(3, 600)
    client.app.dependency_overrides[get_settings] = lambda: s
    client.app.dependency_overrides[get_image_storage] = lambda: storage
    client.app.dependency_overrides[get_upload_rate_limiter] = lambda: limiter
    assert client.post("/uploads/images", files=files(JPEG, JPEG)).status_code == 201
    r = client.post("/uploads/images", files=files(JPEG, JPEG))
    assert r.status_code == 429
    assert len(storage.calls) == 2


def test_rate_limiter_window_slides():
    now = [0.0]
    limiter = RateLimiter(2, 10, clock=lambda: now[0])
    assert limiter.try_acquire("a") and limiter.try_acquire("a")
    assert not limiter.try_acquire("a")
    assert limiter.try_acquire("b")
    now[0] = 10.5
    assert limiter.try_acquire("a")


def test_oversized_request_is_refused_before_reading(client, monkeypatch):
    monkeypatch.setenv("ITERRA_UPLOAD_MAX_FILES", "1")
    monkeypatch.setenv("ITERRA_UPLOAD_MAX_IMAGE_BYTES", "2048")
    get_settings.cache_clear()
    try:
        r = client.post("/uploads/images", files=files(JPEG + b"\x00" * 400 * 1024))
        assert r.status_code == 413
    finally:
        get_settings.cache_clear()


# ---- configuration and Cloudinary failures --------------------------------


def test_without_credentials_upload_answers_503(client):
    s = Settings(_env_file=None, cloudinary_cloud_name="", cloudinary_api_key="", cloudinary_api_secret=SecretStr(""))
    client.app.dependency_overrides[get_settings] = lambda: s
    r = client.post("/uploads/images", files=files(JPEG))
    assert r.status_code == 503
    assert r.json() == {"detail": "Image upload is not configured on this server."}


def test_storage_failure_answers_502_without_details(upload_client, storage, caplog):
    storage.fail = True
    with caplog.at_level(logging.WARNING):
        r = upload_client.post("/uploads/images", files=files(JPEG))
    assert r.status_code == 502
    assert r.json() == {"detail": "The image service failed. Try again later."}
    assert "TimeoutError" not in r.text
    assert "TimeoutError" in caplog.text  # the server log keeps the reason


def _sdk_storage():
    return CloudinaryImageStorage(settings())


def test_cloudinary_sdk_is_called_signed_secure_and_idempotent(monkeypatch):
    seen = {}

    def fake_upload(data, **options):
        seen.update(options, data=data)
        # Shaped like the SDK's normal upload result (fields the backend reads).
        return {
            "secure_url": f"{PREFIX}v17/iterra/listings/ph_0123456789abcdef.jpg",
            "public_id": "iterra/listings/ph_0123456789abcdef", "version": 17,
            "resource_type": "image", "type": "upload",
            "width": 1200, "height": 900, "bytes": len(data), "format": "jpg",
        }

    monkeypatch.setattr("cloudinary.uploader.upload", fake_upload)
    img = _sdk_storage().upload(JPEG, public_id="ph_0123456789abcdef")
    assert img.secure_url.startswith(PREFIX) and img.width == 1200
    assert seen["data"] == JPEG
    assert seen["secure"] is True and seen["resource_type"] == "image"
    assert seen["folder"] == "iterra/listings"
    assert seen["public_id"] == "ph_0123456789abcdef" and seen["overwrite"] is False
    assert seen["cloud_name"] == CLOUD and seen["api_secret"] == SECRET  # only to the SDK


@pytest.mark.parametrize(
    "answer",
    [
        {"secure_url": "http://res.cloudinary.com/demo-cloud/image/upload/x.jpg", "public_id": "x"},
        {"secure_url": "https://evil.example/x.jpg", "public_id": "x"},
        {"public_id": "x"},
        "not a dict",
    ],
)
def test_unexpected_cloudinary_answers_are_errors(monkeypatch, answer):
    monkeypatch.setattr("cloudinary.uploader.upload", lambda data, **o: answer)
    with pytest.raises(ImageStorageError):
        _sdk_storage().upload(JPEG, public_id=None)


def test_cloudinary_errors_never_carry_the_secret(monkeypatch):
    import cloudinary.exceptions

    def refuse(data, **options):
        raise cloudinary.exceptions.AuthorizationRequired(f"Invalid Signature for api_key {API_KEY} secret {SECRET}")

    monkeypatch.setattr("cloudinary.uploader.upload", refuse)
    with pytest.raises(ImageStorageError) as err:
        _sdk_storage().upload(JPEG, public_id=None)
    assert SECRET not in str(err.value) and API_KEY not in str(err.value)

    def network_down(data, **options):
        raise OSError(f"connection reset while sending {SECRET}")

    monkeypatch.setattr("cloudinary.uploader.upload", network_down)
    with pytest.raises(ImageStorageError) as err:
        _sdk_storage().upload(JPEG, public_id=None)
    assert SECRET not in str(err.value)


def test_secret_is_not_in_settings_repr_or_openapi(client):
    s = settings()
    assert SECRET not in repr(s) and SECRET not in str(s.model_dump())
    assert "api_secret" not in client.get("/openapi.json").text


# ---- listings with uploaded image URLs -------------------------------------


def _urls(n: int) -> list[str]:
    return [f"{PREFIX}v1/iterra/listings/ph_{i:016d}.jpg" for i in range(n)]


def test_listing_stores_and_returns_image_urls(upload_client, valid_listing, db_path):
    import json
    import sqlite3

    uploaded = upload_client.post("/uploads/images", files=files(JPEG, WEBP)).json()["items"]
    refs = [i["secure_url"] for i in uploaded]
    r = upload_client.post("/listings", json={**valid_listing, "photo_count": 2, "image_refs": refs})
    assert r.status_code == 201
    assert r.json()["image_refs"] == refs
    assert upload_client.get("/listings").json()["items"][0]["image_refs"] == refs
    with sqlite3.connect(db_path) as con:
        (stored,) = con.execute("SELECT image_refs FROM listings").fetchone()
    assert json.loads(stored) == refs


@pytest.mark.parametrize(
    "refs",
    [
        ["http://res.cloudinary.com/demo-cloud/image/upload/a.jpg"],
        ["/data/user/0/dz.iterra/app_flutter/draft_photos/a.jpg"],
        ["file:///sdcard/a.jpg"],
        ["https://res.cloudinary.com/demo-cloud/image/upload/a.jpg"] * 2,
    ],
)
def test_broken_image_refs_are_rejected(client, valid_listing, refs):
    r = client.post("/listings", json={**valid_listing, "photo_count": len(refs), "image_refs": refs})
    assert r.status_code == 422
    assert client.get("/listings").json()["total"] == 0


def test_image_count_must_match_photo_count(client, valid_listing):
    r = client.post("/listings", json={**valid_listing, "photo_count": 3, "image_refs": _urls(2)})
    assert r.status_code == 422


def test_with_cloudinary_configured_only_its_images_are_accepted(upload_client, valid_listing):
    other = ["https://res.cloudinary.com/someone-else/image/upload/v1/x.jpg"]
    r = upload_client.post("/listings", json={**valid_listing, "photo_count": 1, "image_refs": other})
    assert r.status_code == 422
    assert r.json()["detail"][0]["loc"] == ["body", "image_refs"]
    ok = upload_client.post("/listings", json={**valid_listing, "photo_count": 1, "image_refs": _urls(1)})
    assert ok.status_code == 201


# ---- idempotent publishing (retry never duplicates) -----------------------


def test_same_idempotency_key_returns_the_first_listing(client, valid_listing):
    body = {**valid_listing, "photo_count": 2, "image_refs": _urls(2)}
    h = {"Idempotency-Key": "d1765380000000-k8f2a9c1"}
    first = client.post("/listings", json=body, headers=h)
    again = client.post("/listings", json=body, headers=h)
    assert first.status_code == again.status_code == 201
    assert again.json() == first.json()
    assert again.headers["idempotent-replayed"] == "true"
    assert "idempotent-replayed" not in first.headers
    assert client.get("/listings").json()["total"] == 1
    other = client.post("/listings", json=body, headers={"Idempotency-Key": "another-key-123"})
    assert other.json()["id"] != first.json()["id"]
    assert client.get("/listings").json()["total"] == 2


def test_idempotency_survives_a_restart(db_path, valid_listing):
    from tests.conftest import make_client, sign_in

    h = {"Idempotency-Key": "draft-key-abcdef"}
    with make_client(db_path) as c:
        sign_in(c)
        first = c.post("/listings", json=valid_listing, headers=h).json()
    with make_client(db_path) as c:
        sign_in(c)
        again = c.post("/listings", json=valid_listing, headers=h).json()
        assert c.get("/listings").json()["total"] == 1
    assert again["id"] == first["id"]


@pytest.mark.parametrize("key", ["short", "spaces are bad", "x" * 65])
def test_bad_idempotency_key_is_rejected(client, valid_listing, key):
    r = client.post("/listings", json=valid_listing, headers={"Idempotency-Key": key})
    assert r.status_code == 422
    assert client.get("/listings").json()["total"] == 0


def test_rejected_listing_does_not_use_up_its_key(client, valid_listing):
    h = {"Idempotency-Key": "draft-key-abcdef"}
    assert client.post("/listings", json={**valid_listing, "price": 0}, headers=h).status_code == 422
    assert client.post("/listings", json=valid_listing, headers=h).status_code == 201


def test_real_sdk_request_against_a_local_fake_cloudinary(monkeypatch):
    """Runs the real SDK code path (signing, multipart body, answer parsing)
    against a fake Cloudinary API on 127.0.0.1. Nothing leaves the machine."""
    import json
    import threading
    from http.server import BaseHTTPRequestHandler, HTTPServer

    import cloudinary

    seen: dict = {}

    class FakeCloudinary(BaseHTTPRequestHandler):
        def do_POST(self):  # noqa: N802
            body = self.rfile.read(int(self.headers["Content-Length"]))
            seen.update(path=self.path, body=body)
            answer = {
                "public_id": "iterra/listings/ph_0123456789abcdef", "version": 1,
                "secure_url": f"{PREFIX}v1/iterra/listings/ph_0123456789abcdef.jpg",
                "resource_type": "image", "type": "upload",
                "width": 10, "height": 10, "bytes": len(JPEG), "format": "jpg",
            }
            data = json.dumps(answer).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", 0), FakeCloudinary)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    monkeypatch.setattr(cloudinary.config(), "upload_prefix", f"http://127.0.0.1:{server.server_port}", raising=False)
    try:
        img = _sdk_storage().upload(JPEG, public_id="ph_0123456789abcdef")
    finally:
        server.shutdown()
    assert img.public_id == "iterra/listings/ph_0123456789abcdef"
    assert seen["path"] == f"/v1_1/{CLOUD}/image/upload"
    body = seen["body"]
    assert JPEG in body
    for field in (b'name="signature"', b'name="api_key"', b'name="timestamp"', b"ph_0123456789abcdef", b"iterra/listings"):
        assert field in body
    assert SECRET.encode() not in body  # the secret signs the request but is never sent
