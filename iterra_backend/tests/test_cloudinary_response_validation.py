"""Strict validation of Cloudinary asset descriptions, for both a normal
upload result and the Admin API resource read during duplicate recovery.

The SDK functions are patched (no credentials, no network). The valid
answers are shaped like the SDK's: a normal upload result carries
`public_id`, `version`, `width`, `height`, `format`, `resource_type`,
`bytes`, `type`, `secure_url` and more (the SDK's own integration tests read
`width`, `height`, `format`, `bytes`, `resource_type`, `version`; Cloudinary's
documented sample response also has `type`). Extra fields are ignored.
Real-account confirmation: scripts/cloudinary_duplicate_probe.py.
"""

from __future__ import annotations

import pytest

from app.services.image_storage import CloudinaryImageStorage, ImageStorageError

from .test_uploads import API_KEY, CLOUD, JPEG, PREFIX, settings

PHOTO_ID = "ph_0123456789abcdef"
FULL_ID = f"iterra/listings/{PHOTO_ID}"
VERSION = 1765446000


def sdk_result(**overrides) -> dict:
    """A normal upload result as the SDK returns it (JSON decoded)."""
    r = {
        "asset_id": "3515c6000a548515f1134043f9785c2f",
        "public_id": FULL_ID,
        "version": VERSION,
        "version_id": "7d2cc533bee9ff39f7da7414b61fce7e",
        "signature": "d0b1009e3271a942836c25756ce3e04d205bf754",
        "width": 1200,
        "height": 900,
        "format": "jpg",
        "resource_type": "image",
        "created_at": "2026-12-11T10:20:00Z",
        "tags": [],
        "bytes": 183422,
        "type": "upload",
        "etag": "f8b3b0b1e7b6f5c4e3d2c1b0a9f8e7d6",
        "placeholder": False,
        "url": f"http://res.cloudinary.com/{CLOUD}/image/upload/v{VERSION}/{FULL_ID}.jpg",
        "secure_url": f"{PREFIX}v{VERSION}/{FULL_ID}.jpg",
        "asset_folder": "iterra/listings",
        "display_name": PHOTO_ID,
        "original_filename": "file",
        "api_key": API_KEY,
    }
    for k, v in overrides.items():
        if v is _MISSING:
            r.pop(k, None)
        else:
            r[k] = v
    return r


class _Missing:
    def __repr__(self) -> str:
        return "MISSING"


_MISSING = _Missing()

# (case id, overrides) — each must be refused, on both paths.
MALFORMED = [
    ("resource_type missing", {"resource_type": _MISSING}),
    ("resource_type video", {"resource_type": "video"}),
    ("resource_type raw", {"resource_type": "raw"}),
    ("type missing", {"type": _MISSING}),
    ("type private", {"type": "private"}),
    ("type authenticated", {"type": "authenticated"}),
    ("format gif", {"format": "gif", "secure_url": f"{PREFIX}v{VERSION}/{FULL_ID}.gif"}),
    ("format missing", {"format": _MISSING}),
    ("format uppercase", {"format": "JPG", "secure_url": f"{PREFIX}v{VERSION}/{FULL_ID}.JPG"}),
    ("format contradicts URL", {"format": "png"}),
    ("width missing", {"width": _MISSING}),
    ("height missing", {"height": _MISSING}),
    ("width zero", {"width": 0}),
    ("height negative", {"height": -5}),
    ("width numeric string", {"width": "1200"}),
    ("height float", {"height": 900.0}),
    ("width boolean", {"width": True}),
    ("bytes missing", {"bytes": _MISSING}),
    ("bytes zero", {"bytes": 0}),
    ("bytes string", {"bytes": "183422"}),
    ("bytes null", {"bytes": None}),
    ("public_id missing", {"public_id": _MISSING}),
    ("public_id empty", {"public_id": ""}),
    ("public_id other asset", {"public_id": "iterra/listings/ph_other00000000",
                                "secure_url": f"{PREFIX}v{VERSION}/iterra/listings/ph_other00000000.jpg"}),
    ("public_id not a string", {"public_id": 123}),
    ("version string", {"version": "1765446000"}),
    ("version contradicts URL", {"version": VERSION + 1}),
    ("secure_url missing", {"secure_url": _MISSING}),
    ("secure_url http", {"secure_url": f"http://res.cloudinary.com/{CLOUD}/image/upload/v{VERSION}/{FULL_ID}.jpg"}),
    ("secure_url other cloud", {"secure_url": f"https://res.cloudinary.com/other-cloud/image/upload/v{VERSION}/{FULL_ID}.jpg"}),
    ("secure_url other host", {"secure_url": f"https://evil.example/{CLOUD}/image/upload/v{VERSION}/{FULL_ID}.jpg"}),
    ("secure_url other asset", {"secure_url": f"{PREFIX}v{VERSION}/iterra/listings/ph_other00000000.jpg"}),
    ("secure_url video", {"secure_url": f"https://res.cloudinary.com/{CLOUD}/video/upload/v{VERSION}/{FULL_ID}.jpg"}),
    ("secure_url transformation", {"secure_url": f"{PREFIX}w_10/v{VERSION}/{FULL_ID}.jpg"}),
    ("secure_url query", {"secure_url": f"{PREFIX}v{VERSION}/{FULL_ID}.jpg?x=https://evil.example"}),
    ("secure_url not a string", {"secure_url": ["https://res.cloudinary.com"]}),
]


@pytest.fixture
def sdk(monkeypatch):
    class Sdk:
        upload_answer: object = None
        resource_answer: object = None
        uploads: list = []
        lookups: list = []

    s = Sdk()
    s.uploads, s.lookups = [], []

    def upload(data, **options):
        s.uploads.append(options)
        return s.upload_answer

    def resource(public_id, **options):
        s.lookups.append(public_id)
        return s.resource_answer

    monkeypatch.setattr("cloudinary.uploader.upload", upload)
    monkeypatch.setattr("cloudinary.api.resource", resource)
    return s


def _storage() -> CloudinaryImageStorage:
    return CloudinaryImageStorage(settings())


# ---- valid answers keep working ---------------------------------------------


def test_valid_normal_upload_result_is_accepted(sdk):
    sdk.upload_answer = sdk_result()
    img = _storage().upload(JPEG, public_id=PHOTO_ID)
    assert img.secure_url == f"{PREFIX}v{VERSION}/{FULL_ID}.jpg"
    assert (img.public_id, img.width, img.height, img.bytes, img.format) == (FULL_ID, 1200, 900, 183422, "jpg")
    assert sdk.lookups == [], "no Admin API call for a normal upload"


@pytest.mark.parametrize("fmt", ["jpg", "png", "webp"])
def test_each_allowed_format_is_accepted(sdk, fmt):
    sdk.upload_answer = sdk_result(format=fmt, secure_url=f"{PREFIX}v{VERSION}/{FULL_ID}.{fmt}")
    assert _storage().upload(JPEG, public_id=PHOTO_ID).format == fmt


def test_valid_result_without_version_segment_or_field_is_accepted(sdk):
    sdk.upload_answer = sdk_result(version=_MISSING, secure_url=f"{PREFIX}{FULL_ID}.jpg")
    assert _storage().upload(JPEG, public_id=PHOTO_ID).secure_url == f"{PREFIX}{FULL_ID}.jpg"


def test_upload_without_photo_id_accepts_cloudinarys_own_public_id(sdk):
    pid = "iterra/listings/qwr8d1kz0m3x"
    sdk.upload_answer = sdk_result(public_id=pid, secure_url=f"{PREFIX}v{VERSION}/{pid}.jpg")
    assert _storage().upload(JPEG, public_id=None).public_id == pid


def test_valid_duplicate_recovery_is_accepted(sdk):
    sdk.upload_answer = {"asset_id": "3515c6", "public_id": FULL_ID, "version": VERSION, "existing": True}
    sdk.resource_answer = sdk_result()
    img = _storage().upload(JPEG, public_id=PHOTO_ID)
    assert img.secure_url == f"{PREFIX}v{VERSION}/{FULL_ID}.jpg" and img.bytes == 183422
    assert sdk.lookups == [FULL_ID]
    assert len(sdk.uploads) == 1 and sdk.uploads[0]["overwrite"] is False


# ---- malformed answers are refused ------------------------------------------


@pytest.mark.parametrize("overrides", [o for _, o in MALFORMED], ids=[i for i, _ in MALFORMED])
def test_malformed_normal_upload_result_is_refused(sdk, overrides):
    sdk.upload_answer = sdk_result(**overrides)
    with pytest.raises(ImageStorageError):
        _storage().upload(JPEG, public_id=PHOTO_ID)
    assert len(sdk.uploads) == 1 and sdk.uploads[0]["overwrite"] is False, "no retry, never overwrite"


@pytest.mark.parametrize("overrides", [o for _, o in MALFORMED], ids=[i for i, _ in MALFORMED])
def test_malformed_duplicate_recovery_resource_is_refused(sdk, overrides):
    sdk.upload_answer = {"public_id": FULL_ID, "existing": True}
    sdk.resource_answer = sdk_result(**overrides)
    with pytest.raises(ImageStorageError):
        _storage().upload(JPEG, public_id=PHOTO_ID)
    assert len(sdk.uploads) == 1 and sdk.uploads[0]["overwrite"] is False, "no retry, never overwrite"


def test_errors_do_not_echo_the_bad_url(sdk):
    sdk.upload_answer = sdk_result(secure_url="https://evil.example/x.jpg")
    with pytest.raises(ImageStorageError) as err:
        _storage().upload(JPEG, public_id=PHOTO_ID)
    assert "evil.example" not in str(err.value)


# ---- version field vs version segment of the URL (strict) -------------------

VERSION_CASES = [
    ("version present, matching segment", {}, True),
    ("version present, no segment", {"secure_url": f"{PREFIX}{FULL_ID}.jpg"}, False),
    ("version present, different segment", {"secure_url": f"{PREFIX}v{VERSION - 1}/{FULL_ID}.jpg"}, False),
    ("version absent, no segment", {"version": _MISSING, "secure_url": f"{PREFIX}{FULL_ID}.jpg"}, True),
    ("version absent, segment present", {"version": _MISSING}, False),
]


@pytest.mark.parametrize("path", ["normal upload", "duplicate recovery"])
@pytest.mark.parametrize(
    "overrides,accepted", [(o, a) for _, o, a in VERSION_CASES], ids=[i for i, _, _ in VERSION_CASES]
)
def test_url_version_segment_must_match_the_version_field(sdk, path, overrides, accepted):
    answer = sdk_result(**overrides)
    if path == "normal upload":
        sdk.upload_answer = answer
    else:
        sdk.upload_answer = {"public_id": FULL_ID, "existing": True}
        sdk.resource_answer = answer
    if accepted:
        img = _storage().upload(JPEG, public_id=PHOTO_ID)
        assert img.secure_url == answer["secure_url"], "the URL Cloudinary returned, unchanged"
    else:
        with pytest.raises(ImageStorageError, match="not the asset's own"):
            _storage().upload(JPEG, public_id=PHOTO_ID)
    assert len(sdk.uploads) == 1 and sdk.uploads[0]["overwrite"] is False
