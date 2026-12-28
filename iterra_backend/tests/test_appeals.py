"""The owner, the moderators, what people are told, and their appeals."""

import pytest
from sqlalchemy import text

from app.core.config import Settings, get_settings
from app.routers.auth import get_email_sender
from tests.conftest import PASSWORD, make_client
from tests.people import Person, refused
from tests.test_moderation import decide, engine, report  # noqa: F401


class Mailbox:
    def __init__(self):
        self.sent = []

    def send(self, to, *, subject, text, html):
        self.sent.append((to, subject, text))


@pytest.fixture
def mailbox():
    return Mailbox()


@pytest.fixture
def server(db_path, mailbox):
    with make_client(db_path) as c:
        c.app.dependency_overrides[get_settings] = lambda: Settings(
            _env_file=None, owner_email="Owner@example.test", moderator_emails="nadia@example.test"
        )
        c.app.dependency_overrides[get_email_sender] = lambda: mailbox
        yield c


def verified(server, engine, name):  # noqa: F811
    person = Person(server, name)
    with engine.begin() as conn:
        conn.execute(text("UPDATE users SET email_verified_at = '2026-12-01' WHERE id = :id"), {"id": person.id})
    return person


@pytest.fixture
def owner(server, engine):  # noqa: F811
    return verified(server, engine, "Owner")


@pytest.fixture
def nadia(server, engine):  # noqa: F811
    return verified(server, engine, "Nadia")


@pytest.fixture
def amel(server, engine):  # noqa: F811
    return verified(server, engine, "Amel")


@pytest.fixture
def bilal(server):
    return Person(server, "Bilal")


@pytest.fixture
def item(amel, valid_listing):
    return amel.publish(valid_listing)


def about(bilal, amel):
    return report(bilal, target="person", user_id=amel.id, reason="fraud")["id"]


def appeal(person, action_id, message="I think this is a mistake."):
    return person.post(f"/me/moderation/{action_id}/appeal", {"message": message})


def latest(person):
    return person.ok("GET", "/me/moderation")[0]


# ---- Roles ----
def test_roles_come_from_the_settings_only(owner, nadia, amel):
    assert [p.ok("GET", "/me")["role"] for p in (owner, nadia, amel)] == ["owner", "moderator", "user"]
    for field in ("role", "is_moderator"):
        amel.call("PATCH", "/me", json={field: "owner"})
    assert amel.ok("GET", "/me")["role"] == "user"
    assert "role" not in nadia.ok("GET", f"/users/{owner.id}")


def test_an_unverified_address_gives_nothing(server):
    impostor = Person(server, "Owner")
    assert impostor.ok("GET", "/me")["role"] == "user"
    refused(impostor.get("/admin/overview"), 404, "not_found")


def test_the_only_moderator_is_the_owner():
    assert Settings(_env_file=None, moderator_emails="a@b.dz, c@b.dz").owner_address == "a@b.dz"


@pytest.mark.parametrize("path", ["/admin/appeals", "/admin/actions", "/admin/appeals/1"])
def test_some_routes_are_for_the_owner(owner, nadia, amel, path):
    for person in (nadia, amel):
        refused(person.get(path), 404, "not_found")
    assert owner.get(path).status_code == (404 if path.endswith("/1") else 200)


def test_what_a_moderator_may_not_do(owner, nadia, amel, bilal):
    r = about(bilal, amel)
    for body in ({"action": "suspend", "days": 7}, {"action": "disable"}, {"action": "reinstate"}):
        refused(nadia.post(f"/admin/reports/{r}/decision", body), 403, "owner_only")
    assert amel.get("/me").status_code == 200
    decide(nadia, r, "restrict", days=1)
    about_owner = report(bilal, target="person", user_id=owner.id, reason="spam")["id"]
    refused(nadia.post(f"/admin/reports/{about_owner}/decision", {"action": "warn"}), 403, "not_on_moderators")
    about_nadia = report(bilal, target="person", user_id=nadia.id, reason="spam")["id"]
    decide(owner, about_nadia, "warn")  # the owner may


# ---- The dashboard ----
def test_overview(owner, amel, bilal, item):
    empty = owner.ok("GET", "/admin/overview")
    assert empty["total_reports"] == empty["outstanding"] == 0 and empty["recent_accounts"] == []
    first = report(bilal, target="listing", listing_id=item["id"], reason="prohibited")["id"]
    second = about(bilal, amel)
    decide(owner, second, "restrict", days=2)
    view = owner.ok("GET", "/admin/overview")
    assert view["reports"]["submitted"] == 1 and view["reports"]["resolved"] == 1 and view["outstanding"] == 1
    assert view["restricted_accounts"] == 1 and view["suspended_accounts"] == 0
    assert view["recent_accounts"][0]["user"]["id"] == amel.id and view["recent_accounts"][0]["reports"] == 2
    assert view["recent_listings"][0]["listing"]["id"] == item["id"] and view["recent_listings"][0]["last_report_id"] == first
    appeal(amel, latest(amel)["id"])
    assert owner.ok("GET", "/admin/overview")["outstanding"] == 2


def test_searching_and_filtering_reports(server, owner, amel, bilal, item):
    one = report(bilal, target="listing", listing_id=item["id"], reason="prohibited", details="Sells 100% medicine")["id"]
    two = report(Person(server, "Chahra"), target="person", user_id=bilal.id, reason="harassment")["id"]

    def found(query):
        return [r["id"] for r in owner.ok("GET", f"/admin/reports?{query}")["items"]]

    assert found("") == [two, one]
    assert found("target=listing") == [one] and found("reason=harassment") == [two]
    assert found("q=medicine") == found("q=wool") == found("q=amel") == [one]
    assert found("q=chahra%20bilal") == [two] and found(f"q=%23{one}") == [one]
    assert found("q=%25") == [one] and found("q=nothing") == []
    assert found("q=bilal&status=submitted&target=person") == [two]


# ---- What is recorded and told ----
def test_a_warning_says_why(owner, amel, bilal, mailbox):
    decide(owner, about(bilal, amel), "warn", note="Secret remark")
    told = amel.ok("GET", "/me/notifications")["items"][0]
    assert told["kind"] == "account_warning" and told["params"]["reason"] == "fraud"
    notice = latest(amel)
    assert told["params"]["action_id"] == notice["id"]
    assert (notice["action"], notice["reason"], notice["can_appeal"]) == ("warn", "fraud", True)
    sent = [m for m in mailbox.sent if "Iterra code" not in m[1]]
    everything = str(notice) + str(told) + str(sent)
    for secret in ("Secret remark", "Bilal", "bilal", "Owner"):
        assert secret not in everything
    ((to, subject, body),) = sent
    assert to == amel.email and "warning" in subject.lower() and "fraud" in body


def test_the_moderator_can_name_another_rule(owner, amel, bilal):
    decide(owner, about(bilal, amel), "warn", reason="spam")
    assert latest(amel)["reason"] == "spam"
    r = about(bilal, amel)
    assert owner.post(f"/admin/reports/{r}/decision", {"action": "warn", "reason": "I feel like it"}).status_code == 422


def test_the_audit_log(owner, amel, bilal, item, engine):  # noqa: F811
    r = report(bilal, target="listing", listing_id=item["id"], reason="prohibited")["id"]
    decide(owner, r, "review")
    decide(owner, r, "remove_listing", note="Medicine")
    decide(owner, about(bilal, amel), "suspend", days=7)
    log = owner.ok("GET", "/admin/actions")["items"]
    assert [(a["action"], a["previous_status"], a["new_status"], a["reason"]) for a in log] == [
        ("suspend", "active", "suspended", "fraud"),
        ("remove_listing", "active", "removed", "prohibited"),
        ("review", "submitted", "under_review", ""),
    ]
    assert log[1]["moderator_name"] == "Owner" and log[1]["user_name"] == "Amel" and log[1]["listing_title"] == item["title"]
    assert log[1]["report_id"] == r and log[1]["note"] == "Medicine" and log[1]["created_at"]
    assert [a["id"] for a in owner.ok("GET", f"/admin/actions?before_id={log[1]['id']}")["items"]] == [log[2]["id"]]
    assert len(owner.ok("GET", "/admin/actions?action=suspend")["items"]) == 1
    for method in ("PUT", "PATCH", "DELETE"):
        assert owner.call(method, f"/admin/actions/{log[0]['id']}").status_code in (404, 405)
    from sqlalchemy.orm import Session

    from app.models.moderation import ModerationActionRecord

    with Session(engine) as db:
        db.get(ModerationActionRecord, log[0]["id"]).note = "rewritten"
        with pytest.raises(RuntimeError):
            db.commit()


# ---- Appeals ----
def test_an_appeal_changes_nothing_by_itself(owner, amel, bilal, item, valid_listing):
    decide(owner, about(bilal, amel), "restrict", days=5)
    notice = latest(amel)
    sent = appeal(amel, notice["id"])  # a restricted person can appeal
    assert sent.status_code == 201 and sent.json()["status"] == "submitted"
    refused(amel.post("/listings", valid_listing), 403, "account_restricted")
    refused(appeal(amel, notice["id"]), 409, "already_appealed")
    assert latest(amel)["appeal"]["status"] == "submitted" and not latest(amel)["can_appeal"]
    assert owner.notifications()[0] == "appeal_received"
    page = owner.ok("GET", "/admin/appeals?status=submitted")
    assert page["counts"]["submitted"] == 1
    assert page["items"][0]["user"]["id"] == amel.id and page["items"][0]["decision"]["action"] == "restrict"
    assert page["items"][0]["account"]["restricted_until"]


def test_accepting_takes_the_restriction_back(owner, amel, bilal, valid_listing, mailbox):
    decide(owner, about(bilal, amel), "restrict", days=5)
    number = appeal(amel, latest(amel)["id"]).json()["id"]
    path = f"/admin/appeals/{number}/decision"
    assert owner.ok("POST", path, {"action": "review"})["status"] == "under_review"
    done = owner.ok("POST", path, {"action": "accept", "answer": "Sorry about that.", "note": "Wrong person"})
    assert done["status"] == "accepted" and done["account"]["restricted_until"] is None
    amel.ok("POST", "/listings", valid_listing)
    mine = amel.ok("GET", "/me/moderation")
    assert mine[0]["action"] == "reinstate" and mine[1]["appeal"]["answer"] == "Sorry about that."
    assert "Wrong person" not in str(mine) and amel.notifications()[0] == "appeal_accepted"
    assert "Sorry about that." in mailbox.sent[-1][2]
    log = owner.ok("GET", "/admin/actions")["items"][0]
    assert (log["appeal_id"], log["action"], log["previous_status"], log["new_status"]) == (number, "reinstate", "restricted", "active")
    assert owner.ok("POST", path, {"action": "accept"})["status"] == "accepted"  # a second tap
    refused(owner.post(path, {"action": "reject"}), 409, "appeal_closed")


def test_rejecting_keeps_the_decision(owner, amel, bilal, valid_listing):
    decide(owner, about(bilal, amel), "restrict", days=5)
    number = appeal(amel, latest(amel)["id"]).json()["id"]
    owner.ok("POST", f"/admin/appeals/{number}/decision", {"action": "reject", "answer": "The messages are clear."})
    refused(amel.post("/listings", valid_listing), 403, "account_restricted")
    assert amel.notifications()[0] == "appeal_rejected" and latest(amel)["appeal"]["status"] == "rejected"


def test_a_removed_listing_comes_back(server, owner, amel, bilal, item):
    r = report(bilal, target="listing", listing_id=item["id"], reason="prohibited")["id"]
    decide(owner, r, "remove_listing")
    notice = latest(amel)
    assert notice["listing_title"] == item["title"]
    number = appeal(amel, notice["id"]).json()["id"]
    refused(server.get(f"/listings/{item['id']}"), 404, "not_found")
    done = owner.ok("POST", f"/admin/appeals/{number}/decision", {"action": "accept"})
    assert done["status"] == "accepted"
    assert server.get(f"/listings/{item['id']}").json()["status"] == "active"
    assert latest(amel)["action"] == "restore_listing"


def test_a_later_decision_stays(owner, amel, bilal):
    decide(owner, about(bilal, amel), "restrict", days=1)
    first = latest(amel)["id"]
    decide(owner, about(bilal, amel), "restrict", days=30)
    number = appeal(amel, first).json()["id"]
    done = owner.ok("POST", f"/admin/appeals/{number}/decision", {"action": "accept"})
    assert done["account"]["restricted_until"]


def test_only_my_own_decisions(owner, amel, bilal):
    decide(owner, about(bilal, amel), "warn")
    number = latest(amel)["id"]
    refused(appeal(bilal, number), 404, "not_found")
    assert bilal.ok("GET", "/me/moderation") == []
    assert appeal(amel, number, "short").status_code == 422
    decide(owner, about(bilal, amel), "reinstate")
    refused(appeal(amel, latest(amel)["id"]), 404, "not_found")  # nothing to appeal


def test_there_is_a_time_limit(owner, amel, bilal, engine):  # noqa: F811
    decide(owner, about(bilal, amel), "warn")
    with engine.begin() as conn:
        conn.execute(text("UPDATE moderation_actions SET created_at = '2026-01-01 00:00:00'"))
    assert not latest(amel)["can_appeal"]
    refused(appeal(amel, latest(amel)["id"]), 409, "appeal_too_late")


# ---- Suspended: no way to sign in, but a way to answer ----
def test_a_disabled_person_can_still_appeal(server, owner, amel, bilal, mailbox):
    decide(owner, about(bilal, amel), "disable")
    refused(amel.get("/me"), 401, "session_expired")
    login = {"email": amel.email, "password": PASSWORD}
    said = server.post("/auth/login", json=login).json()
    assert (said["code"], said["until"], said["reason"], said["appeal"], said["can_appeal"]) == (
        "account_suspended", None, "fraud", None, True,
    )  # fmt: skip
    assert "disabled" in mailbox.sent[-1][1]
    message = {"message": "Somebody else used my phone."}
    refused(server.post("/auth/appeal", json={**login, "password": "wrong", **message}), 401, "invalid_credentials")
    refused(server.post("/auth/appeal", json={"email": bilal.email, "password": PASSWORD, **message}), 404, "not_found")
    assert server.post("/auth/appeal", json={**login, **message}).status_code == 201
    refused(server.post("/auth/appeal", json={**login, **message}), 409, "already_appealed")
    said = server.post("/auth/login", json=login).json()
    assert said["appeal"]["status"] == "submitted" and not said["can_appeal"]
    (waiting,) = owner.ok("GET", "/admin/appeals")["items"]
    assert waiting["message"] == message["message"] and waiting["account"]["suspended"]
    owner.ok("POST", f"/admin/appeals/{waiting['id']}/decision", {"action": "accept"})
    assert server.post("/auth/login", json=login).status_code == 200


def test_a_wrong_password_learns_nothing_about_a_suspension(server, owner, amel, bilal):
    decide(owner, about(bilal, amel), "disable")
    answer = server.post("/auth/login", json={"email": amel.email, "password": "wrong"})
    assert set(answer.json()) == {"code", "detail"} or "reason" not in answer.json()
