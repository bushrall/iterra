"""Reports, and what the moderators do with them."""

import pytest
from sqlalchemy import text

from app.core.config import Settings, get_settings
from app.database import create_db_engine
from tests.conftest import PASSWORD, make_client
from tests.people import Person, refused


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        c.app.dependency_overrides[get_settings] = lambda: Settings(
            _env_file=None, moderator_emails="Nadia@example.test, other@example.test"
        )
        yield c


@pytest.fixture
def engine(db_path):
    engine = create_db_engine(f"sqlite:///{db_path}")
    yield engine
    engine.dispose()


@pytest.fixture
def nadia(server, engine):
    """The moderator."""
    person = Person(server, "Nadia")
    refused(person.get("/admin/reports"), 404, "not_found")  # the address alone is not enough
    with engine.begin() as conn:
        conn.execute(text("UPDATE users SET email_verified_at = '2026-12-01' WHERE id = :id"), {"id": person.id})
    assert person.ok("GET", "/me")["is_moderator"]
    return person


@pytest.fixture
def amel(server):
    return Person(server, "Amel")


@pytest.fixture
def bilal(server):
    return Person(server, "Bilal")


@pytest.fixture
def item(amel, valid_listing):
    return amel.publish(valid_listing)


def report(person, **data) -> dict:
    return person.ok("POST", "/me/reports", data)


def decide(moderator, report_id, action, **more) -> dict:
    return moderator.ok("POST", f"/admin/reports/{report_id}/decision", {"action": action, **more})


def test_reports_are_checked_and_not_repeated(server, amel, bilal, item):
    first = report(bilal, target="person", user_id=amel.id, reason="fraud", details="Asked for money first")
    again = bilal.post("/me/reports", {"target": "person", "user_id": amel.id, "reason": "spam"})
    assert again.status_code == 200 and again.json()["id"] == first["id"] and again.json()["already_reported"]
    assert report(bilal, target="listing", listing_id=item["id"], reason="spam_duplicate")["id"] != first["id"]
    assert report(Person(server, "Chahra"), target="listing", listing_id=item["id"], reason="scam")  # an older app
    for wrong in (
        {"target": "person", "user_id": amel.id, "reason": "ugly"},
        {"target": "person", "user_id": amel.id, "reason": "incorrect_info"},
        {"target": "listing", "listing_id": item["id"], "reason": "harassment"},
        {"target": "listing", "user_id": amel.id, "reason": "other"},
    ):
        assert bilal.post("/me/reports", wrong).status_code == 422
    refused(amel.post("/me/reports", {"target": "listing", "listing_id": item["id"], "reason": "other"}), 422, "own_report")
    # Nothing happens to anybody because of a report.
    assert server.get(f"/users/{amel.id}").status_code == server.get(f"/listings/{item['id']}").status_code == 200
    assert amel.notifications() == []


def test_only_moderators_moderate(amel, bilal, item):
    sent = report(bilal, target="listing", listing_id=item["id"], reason="prohibited")
    for method, path, body in (
        ("GET", "/admin/reports", None),
        ("GET", f"/admin/reports/{sent['id']}", None),
        ("POST", f"/admin/reports/{sent['id']}/decision", {"action": "dismiss"}),
    ):
        for person in (amel, bilal):
            refused(person.call(method, path, json=body), 404, "not_found")
    assert not amel.ok("GET", "/me")["is_moderator"]


def test_a_report_from_a_conversation_keeps_its_messages(nadia, amel, bilal, item):
    chat = bilal.open_chat(item["id"])
    message = amel.ok("POST", f"/conversations/{chat}/messages", {"text": "Pay me first"})["messages"][-1]
    sent = report(bilal, target="person", user_id=amel.id, reason="fraud", conversation_id=chat)
    assert "evidence" not in sent
    amel.ok("DELETE", f"/messages/{message['id']}?for=everyone")
    detail = nadia.ok("GET", f"/admin/reports/{sent['id']}")
    assert [m["body"] for m in detail["evidence"]["messages"]] == ["Pay me first"]
    assert detail["evidence"]["person"]["display_name"] == "Amel"
    refused(
        nadia.post("/me/reports", {"target": "person", "user_id": amel.id, "reason": "fraud", "conversation_id": chat}),
        404, "not_found",
    )  # fmt: skip


def test_the_course_of_a_report(nadia, amel, bilal, item):
    sent = report(bilal, target="listing", listing_id=item["id"], reason="misleading")
    page = nadia.ok("GET", "/admin/reports?status=submitted")
    assert [r["id"] for r in page["items"]] == [sent["id"]] and page["counts"]["submitted"] == 1
    assert page["items"][0]["subject"]["id"] == amel.id and page["items"][0]["listing"]["id"] == item["id"]
    assert decide(nadia, sent["id"], "review")["status"] == "under_review"
    assert decide(nadia, sent["id"], "flag", note="Ask for a new photo")["status"] == "action_required"
    assert bilal.notifications() == []
    detail = decide(nadia, sent["id"], "dismiss", note="Photo is fine")
    assert detail["status"] == "dismissed" and detail["account"]["reports_received"] == 1
    assert [(a["action"], a["note"], a["moderator_name"]) for a in detail["actions"]] == [
        ("dismiss", "Photo is fine", "Nadia"), ("flag", "Ask for a new photo", "Nadia"), ("review", "", "Nadia"),
    ]  # fmt: skip
    # The reporter learns that it ended, not how or by whom.
    (mine,) = bilal.ok("GET", "/me/reports")
    assert mine["status"] == "dismissed" and "note" not in str(mine) and bilal.notifications() == ["report_updated"]
    # Settled: the same thing can be reported again.
    assert not report(bilal, target="listing", listing_id=item["id"], reason="misleading")["already_reported"]


def test_removing_a_reported_listing(server, nadia, amel, bilal, item):
    chat = bilal.open_chat(item["id"])
    bilal.reserve(chat)
    sent = report(bilal, target="listing", listing_id=item["id"], reason="prohibited")
    assert decide(nadia, sent["id"], "remove_listing")["status"] == "resolved"
    refused(server.get(f"/listings/{item['id']}"), 404, "not_found")
    assert amel.notifications()[0] == "listing_taken_down"
    assert bilal.ok("GET", "/me/reservations")[0]["status"] == "cancelled"


def test_warning_and_restricting(nadia, amel, bilal, item, valid_listing):
    sent = report(bilal, target="person", user_id=amel.id, reason="harassment")
    decide(nadia, sent["id"], "warn")
    assert amel.notifications()[0] == "account_warning"
    assert nadia.post(f"/admin/reports/{sent['id']}/decision", {"action": "restrict"}).status_code == 422
    decide(nadia, sent["id"], "restrict", days=3)
    assert amel.ok("GET", "/me")["restricted_until"]
    refused(amel.post("/listings", valid_listing), 403, "account_restricted")
    chat = bilal.open_chat(item["id"])
    refused(amel.post(f"/conversations/{chat}/messages", {"text": "Hi"}), 403, "account_restricted")
    decide(nadia, sent["id"], "reinstate")
    amel.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})


def test_suspending_and_reinstating(server, nadia, amel, bilal, item, engine):
    chat = bilal.open_chat(item["id"])
    bilal.reserve(chat)
    sent = report(bilal, target="person", user_id=amel.id, reason="fraud")
    detail = decide(nadia, sent["id"], "suspend", days=7)
    assert detail["account"]["suspended"] and detail["account"]["suspended_until"]
    refused(amel.get("/me"), 401, "session_expired")
    login = {"email": amel.email, "password": PASSWORD}
    answer = server.post("/auth/login", json=login, headers={"Authorization": ""})
    refused(answer, 403, "account_suspended")
    assert answer.json()["until"]
    refused(server.post("/auth/login", json={**login, "password": "x"}), 401, "invalid_credentials")
    refused(server.get(f"/users/{amel.id}"), 404, "not_found")
    refused(server.get(f"/listings/{item['id']}"), 404, "not_found")
    assert server.get("/listings").json()["total"] == 0
    assert bilal.ok("GET", "/me/reservations")[0]["status"] == "cancelled"
    refused(bilal.post(f"/conversations/{chat}/messages", {"text": "Hi"}), 403, "account_closed")
    # Over by itself when the time has passed.
    with engine.begin() as conn:
        conn.execute(text("UPDATE users SET suspended_until = '2020-01-01 00:00:00' WHERE id = :id"), {"id": amel.id})
    assert server.post("/auth/login", json=login).status_code == 200
    assert server.get("/listings").json()["total"] == 1
    # For good, until a moderator changes their mind.
    detail = decide(nadia, sent["id"], "disable")
    assert detail["account"]["suspended"] and detail["account"]["suspended_until"] is None
    refused(server.post("/auth/login", json=login), 403, "account_suspended")
    decide(nadia, sent["id"], "reinstate")
    assert server.post("/auth/login", json=login).status_code == 200


def test_moderators_do_not_act_on_each_other(server, nadia, bilal):
    sent = report(bilal, target="person", user_id=nadia.id, reason="other")
    refused(nadia.post(f"/admin/reports/{sent['id']}/decision", {"action": "disable"}), 403, "not_on_moderators")
    assert nadia.ok("GET", f"/admin/reports/{sent['id']}")["actions"] == []
