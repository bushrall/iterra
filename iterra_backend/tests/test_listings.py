import sqlite3
from datetime import datetime

import pytest
from sqlalchemy.exc import OperationalError

from app.routers.listings import get_listing_service
from tests.conftest import make_client, sign_in


def test_health(client):
    assert client.get("/health").json() == {"status": "ok"}


def test_get_listings_on_empty_database(client):
    response = client.get("/listings")
    assert response.status_code == 200
    assert response.json() == {"items": [], "count": 0, "total": 0}


def test_post_listing_returns_created_listing(client, valid_listing):
    response = client.post("/listings", json=valid_listing)
    assert response.status_code == 201
    body = response.json()
    assert isinstance(body["id"], int)
    assert response.headers["location"] == f"/listings/{body['id']}"
    assert body["status"] == "active"
    assert body["open_to_offers"] is False
    assert body["image_refs"] == []
    assert body["attributes"][0]["label"]["fr"] == "Taille"
    assert body["created_at"].endswith("Z")
    datetime.fromisoformat(body["created_at"].replace("Z", "+00:00"))
    for key in ("title", "price", "category_id", "condition", "wilaya_id", "photo_count"):
        assert body[key] == valid_listing[key]
    # The seller is the signed-in account, whatever the request says.
    me = client.get("/me").json()
    assert body["seller_id"] == str(me["id"]) and body["seller"]["id"] == me["id"]


def test_post_assigns_unique_ids_and_get_lists_newest_first(client, valid_listing):
    first = client.post("/listings", json=valid_listing).json()
    second = client.post("/listings", json={**valid_listing, "title": "Desk lamp", "category_id": "home"}).json()
    assert first["id"] != second["id"]
    body = client.get("/listings").json()
    assert body["count"] == body["total"] == 2
    assert [i["id"] for i in body["items"]] == [second["id"], first["id"]]


def test_listing_is_written_to_sqlite(client, db_path, valid_listing):
    created = client.post("/listings", json=valid_listing).json()
    with sqlite3.connect(db_path) as con:
        row = con.execute("SELECT title, price, owner_id FROM listings WHERE id = ?", (created["id"],)).fetchone()
    assert row == ("Wool coat, camel", 4800, client.get("/me").json()["id"])


def test_listing_survives_a_restart(db_path, valid_listing):
    with make_client(db_path) as first_run:
        sign_in(first_run)
        created = first_run.post("/listings", json=valid_listing).json()
    # A new app and a new engine on the same file, as after a server restart.
    with make_client(db_path) as second_run:
        items = second_run.get("/listings").json()["items"]
    assert [i["id"] for i in items] == [created["id"]]


def test_pagination(client, valid_listing):
    for n in range(3):
        client.post("/listings", json={**valid_listing, "title": f"Item {n}"})
    body = client.get("/listings", params={"limit": 2, "offset": 1}).json()
    assert body["count"] == 2 and body["total"] == 3
    assert [i["title"] for i in body["items"]] == ["Item 1", "Item 0"]
    assert client.get("/listings", params={"limit": 0}).status_code == 422


@pytest.mark.parametrize(
    "missing", ["title", "price", "category_id", "condition", "wilaya_id"]
)
def test_missing_required_field_is_rejected(client, valid_listing, missing):
    del valid_listing[missing]
    response = client.post("/listings", json=valid_listing)
    assert response.status_code == 422
    assert any(missing in e["loc"] for e in response.json()["detail"])


@pytest.mark.parametrize(
    "field, value",
    [
        ("title", "   "),
        ("title", "x" * 81),
        ("price", 0),
        ("price", -5),
        ("price", "cheap"),
        ("category_id", "spaceships"),
        ("wilaya_id", "paris"),
        ("condition", "broken"),
        ("photo_count", 0),
        ("photo_count", 9),
        ("image_refs", [""]),
        ("attributes", [{"label": {"en": "Size"}, "value": {"en": "M", "fr": "M", "ar": "M"}}]),
    ],
)
def test_invalid_value_is_rejected(client, valid_listing, field, value):
    response = client.post("/listings", json={**valid_listing, field: value})
    assert response.status_code == 422


@pytest.mark.parametrize("field, value", [("id", 99), ("status", "sold"), ("created_at", "2020-01-01T00:00:00Z")])
def test_client_cannot_set_server_fields(client, valid_listing, field, value):
    assert client.post("/listings", json={**valid_listing, field: value}).status_code == 422


def test_malformed_json_is_rejected(client):
    response = client.post("/listings", content=b"{not json", headers={"content-type": "application/json"})
    assert response.status_code == 422


def test_rejected_listing_is_not_stored(client, valid_listing):
    client.post("/listings", json={**valid_listing, "price": -1})
    assert client.get("/listings").json()["total"] == 0


class _BrokenService:
    def list_listings(self, *_, **__):
        raise OperationalError("SELECT", {}, Exception("disk I/O error"))

    def publish(self, *_):
        raise OperationalError("INSERT", {}, Exception("database is locked"))


def test_database_errors_return_503_without_details(client, valid_listing):
    client.app.dependency_overrides[get_listing_service] = lambda: _BrokenService()
    for response in (client.get("/listings"), client.post("/listings", json=valid_listing)):
        assert response.status_code == 503
        assert response.json() == {"detail": "The database is unavailable. Try again later."}
        assert "locked" not in response.text and "disk" not in response.text
