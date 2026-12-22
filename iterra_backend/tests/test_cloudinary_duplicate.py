"""Duplicate upload recovery: the same photo id is uploaded again after
Cloudinary stored it but the answer was lost.

Two kinds of test, both without real Cloudinary credentials or network:

1. End-to-end through the API with the REAL `CloudinaryImageStorage` and the
   REAL Cloudinary SDK, against `tests/fake_cloudinary.py` on 127.0.0.1. The
   fake answers a repeated public id with `"existing": true` and no URL, as
   described in the module; it never returns a normal upload result for a
   duplicate.
2. Unit tests of the recovery rules with the SDK functions patched: missing
   assets, API errors, malformed or foreign answers.

None of this proves Cloudinary's real answer; see the reliability report for
the manual check with a real account.
"""

from __future__ import annotations

import cloudinary
import cloudinary.exceptions
import pytest

from app.core.config import get_settings
from app.core.rate_limit import RateLimiter
from app.routers.uploads import get_upload_rate_limiter
from app.services.image_storage import CloudinaryImageStorage, ImageStorageError

from .fake_cloudinary import FakeCloudinaryServer
from .test_uploads import API_KEY, CLOUD, JPEG, PREFIX, SECRET, files, png_bytes, settings

PHOTO_ID = "ph_0123456789abcdef"
FULL_ID = f"iterra/listings/{PHOTO_ID}"


# ---- 1. End-to-end: real storage + real SDK + local fake Cloudinary --------


@pytest.fixture
def fake_cloudinary(monkeypatch):
    with FakeCloudinaryServer(CLOUD, API_KEY, SECRET) as server:
        # Both the Upload API and the Admin API calls of the SDK go here.
        monkeypatch.setattr(cloudinary.config(), "upload_prefix", server.url, raising=False)
        yield server


@pytest.fixture
def real_storage_client(client, fake_cloudinary):
    """The app as deployed (real `get_image_storage` → CloudinaryImageStorage),
    only the settings point at test credentials."""
    s = settings()
    client.app.dependency_overrides[get_settings] = lambda: s
    client.app.dependency_overrides[get_upload_rate_limiter] = lambda: RateLimiter(0, 60)
    return client


def test_lost_answer_then_retry_recovers_the_original_image_and_publishes(
    real_storage_client, fake_cloudinary, valid_listing
):
    state = fake_cloudinary.state
    photo = png_bytes()

    # 1-2. First upload: Cloudinary stores the image, the answer is lost.
    state.lose_next_upload_answer = True
    lost = real_storage_client.post("/uploads/images", files=files(photo, name="p.png"), data={"photo_ids": PHOTO_ID})
    assert lost.status_code == 502
    assert list(state.assets) == [FULL_ID], "Cloudinary did store the image"
    original = state.full_result(state.assets[FULL_ID])
    assert state.upload_answers == [None]

    # 3-4. Same photo id again: Cloudinary answers "existing", without a URL.
    retry = real_storage_client.post("/uploads/images", files=files(photo, name="p.png"), data={"photo_ids": PHOTO_ID})
    duplicate_answer = state.upload_answers[-1]
    assert duplicate_answer["existing"] is True
    assert "secure_url" not in duplicate_answer, "the fake must not hand back a normal upload result"
    assert state.upload_requests[-1]["overwrite"] == "0"
    assert state.upload_requests[-1]["public_id"] == PHOTO_ID

    # 5. The backend read the stored asset and returns its original URL.
    assert retry.status_code == 201, retry.text
    item = retry.json()["items"][0]
    assert item["secure_url"] == original["secure_url"]
    assert item["public_id"] == FULL_ID
    assert (item["width"], item["height"], item["format"]) == (1, 1, "png")
    assert state.admin_requests == [FULL_ID]
    assert len(state.assets) == 1 and state.assets[FULL_ID].version == original["version"], "never overwritten"

    # 6. The listing is published with that URL.
    listing = {**valid_listing, "photo_count": 1, "image_refs": [item["secure_url"]]}
    created = real_storage_client.post("/listings", json=listing, headers={"Idempotency-Key": "pk_dup_recovery_test_0001"})
    assert created.status_code == 201, created.text
    assert created.json()["image_refs"] == [original["secure_url"]]


def test_first_upload_answers_normally_and_is_signed(real_storage_client, fake_cloudinary):
    response = real_storage_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": PHOTO_ID})
    assert response.status_code == 201
    state = fake_cloudinary.state
    assert response.json()["items"][0]["secure_url"] == state.full_result(state.assets[FULL_ID])["secure_url"]
    assert state.admin_requests == [], "no extra Admin API call for a normal upload"
    assert "existing" not in state.upload_answers[0]


def test_duplicate_answer_with_full_fields_is_still_confirmed_with_the_admin_api(real_storage_client, fake_cloudinary):
    """Even if the duplicate answer carried a URL, the stored asset is what
    is returned, read with the authenticated Admin API."""
    state = fake_cloudinary.state
    state.duplicate_fields = ("asset_id", "public_id", "version", "secure_url", "format", "width", "height", "bytes")
    first = real_storage_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": PHOTO_ID}).json()
    again = real_storage_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": PHOTO_ID})
    assert again.status_code == 201
    assert again.json()["items"][0]["secure_url"] == first["items"][0]["secure_url"]
    assert state.upload_answers[-1]["existing"] is True
    assert state.admin_requests == [FULL_ID]


def test_duplicate_of_an_asset_that_is_gone_is_an_error_not_a_guess(real_storage_client, fake_cloudinary):
    """Cloudinary says "existing" but the asset cannot be read (deleted in
    between): 502, and no URL is made up."""
    state = fake_cloudinary.state
    real_storage_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": PHOTO_ID})
    state.hidden_from_admin_api.add(FULL_ID)
    response = real_storage_client.post("/uploads/images", files=files(JPEG), data={"photo_ids": PHOTO_ID})
    assert state.upload_answers[-1]["existing"] is True
    assert response.status_code == 502
    assert response.json()["detail"] == "The image service failed. Try again later."
    assert "res.cloudinary.com" not in response.text
    assert state.admin_requests == [FULL_ID, PHOTO_ID]


def test_wrong_admin_credentials_are_refused_by_the_fake(fake_cloudinary):
    """The fake's Admin API really checks the credentials (so the recovery
    test above proves the call is authenticated)."""
    import cloudinary.api

    with pytest.raises(cloudinary.exceptions.AuthorizationRequired):
        cloudinary.api.resource(FULL_ID, cloud_name=CLOUD, api_key=API_KEY, api_secret="wrong")


# ---- 2. Recovery rules, SDK functions patched -------------------------------


def _storage(**overrides) -> CloudinaryImageStorage:
    return CloudinaryImageStorage(settings(**overrides))


def _asset(public_id: str = FULL_ID, **overrides) -> dict:
    a = {
        "asset_id": "a1b2c3",
        "public_id": public_id,
        "version": 1712345678,
        "format": "jpg",
        "resource_type": "image",
        "type": "upload",
        "bytes": 1234,
        "width": 800,
        "height": 600,
        "secure_url": f"{PREFIX}v1712345678/{public_id}.jpg",
    }
    a.update(overrides)
    return a


DUPLICATE = {"asset_id": "a1b2c3", "public_id": FULL_ID, "version": 1712345678, "existing": True}


@pytest.fixture
def sdk(monkeypatch):
    """Patches the SDK: `upload` answers `sdk.upload_answer` (or raises it),
    `api.resource` answers from `sdk.assets` (NotFound otherwise) or raises
    `sdk.resource_error`. Records every call."""

    class Sdk:
        upload_answer: object = DUPLICATE
        assets: dict = {FULL_ID: _asset()}
        resource_error: Exception | None = None
        uploads: list = []
        lookups: list = []

    s = Sdk()
    s.uploads, s.lookups, s.assets = [], [], {FULL_ID: _asset()}

    def upload(data, **options):
        s.uploads.append(options)
        if isinstance(s.upload_answer, Exception):
            raise s.upload_answer
        return s.upload_answer

    def resource(public_id, **options):
        s.lookups.append((public_id, options))
        if s.resource_error is not None:
            raise s.resource_error
        if public_id not in s.assets:
            raise cloudinary.exceptions.NotFound(f"Resource not found - {public_id}")
        return s.assets[public_id]

    monkeypatch.setattr("cloudinary.uploader.upload", upload)
    monkeypatch.setattr("cloudinary.api.resource", resource)
    return s


def test_existing_answer_is_resolved_with_an_authenticated_image_lookup(sdk):
    img = _storage().upload(JPEG, public_id=PHOTO_ID)
    assert img.secure_url == _asset()["secure_url"] and img.public_id == FULL_ID
    assert (img.width, img.height, img.bytes, img.format) == (800, 600, 1234, "jpg")
    assert len(sdk.uploads) == 1 and sdk.uploads[0]["overwrite"] is False, "no second upload, never overwrite"
    (looked_up, options), = sdk.lookups
    assert looked_up == FULL_ID
    assert options["resource_type"] == "image" and options["type"] == "upload"
    assert (options["cloud_name"], options["api_key"], options["api_secret"]) == (CLOUD, API_KEY, SECRET)


@pytest.mark.parametrize("flag", [True, "true", "True"])
def test_existing_flag_forms(sdk, flag):
    sdk.upload_answer = {**DUPLICATE, "existing": flag}
    assert _storage().upload(JPEG, public_id=PHOTO_ID).public_id == FULL_ID


@pytest.mark.parametrize("flag", [False, "false", 0, None, "yes"])
def test_not_existing_is_a_normal_answer(sdk, flag):
    sdk.upload_answer = {**_asset(), "existing": flag}
    _storage().upload(JPEG, public_id=PHOTO_ID)
    assert sdk.lookups == []


def test_409_already_exists_is_recovered_the_same_way(sdk):
    sdk.upload_answer = cloudinary.exceptions.AlreadyExists("Resource already exists")
    assert _storage().upload(JPEG, public_id=PHOTO_ID).secure_url == _asset()["secure_url"]


def test_bare_public_id_is_found_when_the_folder_is_not_a_prefix(sdk):
    """Accounts in dynamic folder mode may keep the public id unprefixed."""
    sdk.assets = {PHOTO_ID: _asset(PHOTO_ID)}
    sdk.upload_answer = {"public_id": PHOTO_ID, "existing": True}
    img = _storage().upload(JPEG, public_id=PHOTO_ID)
    assert img.public_id == PHOTO_ID
    assert [p for p, _ in sdk.lookups] == [PHOTO_ID]


def test_reported_public_id_outside_this_upload_is_ignored(sdk):
    sdk.upload_answer = {"public_id": "someone/else", "existing": True}
    _storage().upload(JPEG, public_id=PHOTO_ID)
    assert [p for p, _ in sdk.lookups] == [FULL_ID]


def test_missing_asset_is_an_error(sdk):
    sdk.assets = {}
    with pytest.raises(ImageStorageError, match="not found"):
        _storage().upload(JPEG, public_id=PHOTO_ID)
    assert [p for p, _ in sdk.lookups] == [FULL_ID, PHOTO_ID]
    assert len(sdk.uploads) == 1


@pytest.mark.parametrize(
    "error",
    [
        cloudinary.exceptions.RateLimited("Rate Limit Exceeded"),
        cloudinary.exceptions.GeneralError("General Error"),
        cloudinary.exceptions.AuthorizationRequired(f"Invalid credentials {API_KEY} {SECRET}"),
        OSError("connection reset"),
        TimeoutError(),
    ],
)
def test_admin_api_errors_are_storage_errors_without_secrets(sdk, error):
    sdk.resource_error = error
    with pytest.raises(ImageStorageError) as err:
        _storage().upload(JPEG, public_id=PHOTO_ID)
    assert SECRET not in str(err.value) and API_KEY not in str(err.value)


@pytest.mark.parametrize(
    "asset",
    [
        "not a dict",
        _asset(secure_url=None),
        _asset(secure_url=f"http://res.cloudinary.com/{CLOUD}/image/upload/v1/{FULL_ID}.jpg"),
        _asset(secure_url=f"https://res.cloudinary.com/other-cloud/image/upload/v1/{FULL_ID}.jpg"),
        _asset(secure_url=f"https://evil.example/{CLOUD}/image/upload/v1/{FULL_ID}.jpg"),
        _asset(secure_url=f"{PREFIX}v1/iterra/listings/another_photo_id.jpg"),
        _asset(secure_url=f"{PREFIX}w_10/v1/{FULL_ID}.jpg"),
        _asset(secure_url=f"{PREFIX}v1/{FULL_ID}.jpg?x=https://evil.example"),
        _asset(resource_type="video"),
        _asset(type="private"),
        _asset(type="authenticated"),
        _asset(format="gif"),
        _asset(public_id="iterra/listings/another_photo_id"),
        _asset(width="wide"),
    ],
)
def test_malformed_or_foreign_assets_are_refused(sdk, asset):
    sdk.assets = {FULL_ID: asset}
    with pytest.raises(ImageStorageError):
        _storage().upload(JPEG, public_id=PHOTO_ID)


def test_existing_without_our_public_id_is_an_error(sdk):
    with pytest.raises(ImageStorageError):
        _storage().upload(JPEG, public_id=None)
    assert sdk.lookups == []


def test_normal_answer_for_another_asset_is_refused(sdk):
    sdk.upload_answer = _asset("iterra/listings/another_photo_id")
    with pytest.raises(ImageStorageError):
        _storage().upload(JPEG, public_id=PHOTO_ID)
