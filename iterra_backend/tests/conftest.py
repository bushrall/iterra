"""Every test gets its own SQLite file, so tests never touch data/iterra.db."""

import os

# Before the application is imported: no background thread during the tests.
# The tests call the worker's steps themselves.
os.environ["ITERRA_BACKGROUND_WORKER"] = "false"

from collections.abc import Iterator
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import sessionmaker

from app.core import deps, security
from app.core.config import Settings, get_settings
from app.database import create_db_engine, get_db, init_db
from app.main import create_app


PASSWORD = "correct horse 7"


@pytest.fixture(autouse=True)
def fast_password_hashing(monkeypatch):
    """scrypt with its real cost would add minutes to the suite."""
    monkeypatch.setattr(security, "_N", 2**4)


@pytest.fixture(autouse=True)
def fresh_rate_limits():
    deps._auth_limiter.cache_clear()


def sign_in(client: TestClient, name: str = "Test Person", email: str = "me@example.test") -> dict:
    """Signs `client` in (registering the account the first time) and returns the account."""
    answer = client.post("/auth/register", json={"email": email, "password": PASSWORD, "display_name": name})
    if answer.status_code == 409:
        answer = client.post("/auth/login", json={"email": email, "password": PASSWORD})
    assert answer.status_code in (200, 201), answer.text
    client.headers["Authorization"] = f"Bearer {answer.json()['token']}"
    return answer.json()["user"]


@pytest.fixture
def db_path(tmp_path: Path) -> Path:
    return tmp_path / "test.db"


def make_client(db_path: Path) -> TestClient:
    engine = create_db_engine(f"sqlite:///{db_path}")
    init_db(engine)
    session_factory = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)

    def override_get_db():
        db = session_factory()
        try:
            yield db
        finally:
            db.close()

    # Settings that ignore the local .env (real Cloudinary account), so tests
    # never depend on the developer's configuration. Tests that need an
    # account (upload_client, real_storage_client, ...) override this again.
    test_settings = Settings(_env_file=None)

    app = create_app()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_settings] = lambda: test_settings
    return TestClient(app)


@pytest.fixture
def client(db_path: Path) -> Iterator[TestClient]:
    """A client signed in as an ordinary member."""
    with make_client(db_path) as c:
        sign_in(c)
        yield c


@pytest.fixture
def valid_listing() -> dict:
    return {
        "title": "Wool coat, camel",
        "description": "Worn two winters, dry-cleaned.",
        "price": 4800,
        "category_id": "clothing",
        "condition": "very_good",
        "wilaya_id": "alger",
        # What the Sprint 1 app still sends. The server ignores it.
        "seller_id": "me",
        "open_to_offers": False,
        "photo_count": 3,
        "attributes": [
            {
                "label": {"en": "Size", "fr": "Taille", "ar": "المقاس"},
                "value": {"en": "M", "fr": "M", "ar": "M"},
            }
        ],
    }
