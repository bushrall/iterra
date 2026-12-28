"""Drafts: kept for their owner, invisible to everybody else."""

import pytest

from tests.conftest import make_client
from tests.people import Person, refused
from tests.shared import variant

NOON = "2026-12-20T12:00:00Z"
LATER = "2026-12-20T13:00:00Z"


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        yield c


@pytest.fixture
def amel(server):
    return Person(server, "Amel")


@pytest.fixture
def bilal(server):
    return Person(server, "Bilal")


CONTENT = {
    "category_id": "clothing",
    "title": "Coat nobody may see",
    "description": "Camel",
    "price": 4800,
    "condition": "very_good",
    "wilaya_id": "oran",
    "quantity": 3,
    "variants": [variant("M", "Black", 2), variant("L", "Black", 1)],
    "fields": {"section": "Coats & jackets"},
    "photo_count": 2,
}


def save(person, draft_id="draft_1", edited_at=NOON, **content):
    return person.call("PUT", f"/me/drafts/{draft_id}", json={"edited_at": edited_at, "content": {"category_id": "clothing", **content}})


def test_everything_comes_back(amel):
    assert save(amel, **CONTENT).status_code == 200
    (draft,) = amel.ok("GET", "/me/drafts")
    content = draft["content"]
    assert {k: content[k] for k in CONTENT if k != "variants"} == {k: v for k, v in CONTENT.items() if k != "variants"}
    assert [(v["size"]["en"], v["quantity"]) for v in content["variants"]] == [("M", 2), ("L", 1)]


def test_a_draft_may_be_almost_empty(amel):
    assert save(amel).status_code == 200


def test_the_newer_version_wins(amel):
    save(amel, title="new", edited_at=LATER)
    assert save(amel, title="old", edited_at=NOON).json()["content"]["title"] == "new"
    assert save(amel, title="newest", edited_at="2026-12-20T14:00:00+01:00").json()["content"]["title"] == "newest"
    assert len(amel.ok("GET", "/me/drafts")) == 1


def test_a_clock_that_is_ahead_does_not_win_for_ever(amel):
    assert save(amel, edited_at="2099-01-01T00:00:00Z").json()["edited_at"] < "2099"


def test_nobody_else_sees_or_touches_it(server, amel, bilal):
    save(amel, **CONTENT)
    assert bilal.ok("GET", "/me/drafts") == []
    assert bilal.call("DELETE", "/me/drafts/draft_1").status_code == 204
    save(bilal, title="mine")  # the same id is another draft
    assert amel.ok("GET", "/me/drafts")[0]["content"]["title"] == CONTENT["title"]
    refused(server.get("/me/drafts", headers={"Authorization": ""}), 401, "not_signed_in")


def test_a_draft_is_never_public(server, amel, bilal, valid_listing):
    save(amel, **CONTENT)
    item = amel.publish(valid_listing)
    for person in (bilal, amel):
        for path in (
            "/listings", "/listings?q=nobody", "/listings?wilaya_id=oran", f"/users/{amel.id}/listings", f"/users/{amel.id}",
            f"/listings/{item['id']}/similar", "/me/recommendations?refresh=true", "/me/listings",
        ):  # fmt: skip
            assert "nobody may see" not in person.get(path).text


def test_deleting(amel):
    save(amel)
    assert amel.call("DELETE", "/me/drafts/draft_1").status_code == 204
    assert amel.call("DELETE", "/me/drafts/draft_1").status_code == 204
    assert amel.ok("GET", "/me/drafts") == []


def test_there_is_a_limit(amel):
    for n in range(30):
        assert save(amel, f"draft_{n}").status_code == 200
    refused(save(amel, "draft_30"), 409, "too_many_drafts")
    assert save(amel, "draft_3", title="still editable", edited_at=LATER).status_code == 200


@pytest.mark.parametrize(
    "wrong",
    [
        {"category_id": "houses"}, {"wilaya_id": "paris"}, {"price": -1}, {"quantity": 0}, {"title": "x" * 81},
        {"photos": [{"id": "a", "url": "file:///sdcard/a.jpg"}]}, {"address": "12 rue Didouche"}, {"publish_key": "a b"},
    ],
)  # fmt: skip
def test_nonsense_is_refused(amel, wrong):
    assert save(amel, **wrong).status_code == 422


def test_closing_the_account_deletes_them(server, amel):
    from tests.conftest import PASSWORD

    save(amel)
    assert amel.post("/me/delete", {"password": PASSWORD}).is_success
    from app.database import get_db

    db = next(server.app.dependency_overrides[get_db]())
    from sqlalchemy import text

    assert db.execute(text("SELECT count(*) FROM listing_drafts")).scalar_one() == 0
    db.close()
