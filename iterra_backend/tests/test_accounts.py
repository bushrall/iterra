"""Registration, login, sessions, profiles and closing an account."""

import sqlite3

import pytest

from tests.conftest import PASSWORD, make_client, sign_in
from tests.people import Person, refused


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        yield c


@pytest.fixture
def amel(server):
    return Person(server, "Amel")


def rows(db_path, sql):
    with sqlite3.connect(db_path) as con:
        return con.execute(sql).fetchall()


# ---- Registration ----
def test_register_signs_in_and_returns_my_account(amel):
    me = amel.ok("GET", "/me")
    assert me["email"] == "amel@example.test"
    assert (me["display_name"], me["username"], me["rating"], me["handover_count"]) == ("Amel", "amel", None, 0)


def test_neither_the_password_nor_the_token_is_stored(amel, db_path):
    (stored,) = rows(db_path, "SELECT password_hash FROM users")[0]
    assert stored.startswith("scrypt$") and PASSWORD not in stored
    everything = " ".join(str(r) for r in rows(db_path, "SELECT * FROM auth_sessions"))
    assert amel.token not in everything


def test_an_email_is_registered_once_whatever_its_case(server, amel):
    answer = server.post("/auth/register", json={"email": " AMEL@example.test ", "password": PASSWORD, "display_name": "Other"})
    refused(answer, 409, "email_taken")


def test_same_name_gets_another_username(server, amel):
    answer = server.post("/auth/register", json={"email": "b@example.test", "password": PASSWORD, "display_name": "Amel"})
    assert answer.json()["user"]["username"].startswith("amel.")


def test_arabic_name_gets_a_username(server):
    answer = server.post("/auth/register", json={"email": "b@example.test", "password": PASSWORD, "display_name": "مريم"})
    assert answer.status_code == 201 and answer.json()["user"]["username"].startswith("member")


@pytest.mark.parametrize(
    "change",
    [
        {"email": "not-an-email"},
        {"password": "short"},
        {"display_name": "A"},
        {"username": "no spaces"},
        {"wilaya_id": "paris"},
        {"is_admin": True},
    ],
)
def test_invalid_registration_is_refused(server, change):
    body = {"email": "x@example.test", "password": PASSWORD, "display_name": "Xavier", **change}
    answer = server.post("/auth/register", json=body)
    assert answer.status_code == 422


def test_validation_errors_do_not_repeat_the_password(server):
    answer = server.post("/auth/register", json={"email": "x@example.test", "password": "s3cret!", "display_name": "Xavier"})
    assert answer.status_code == 422 and "s3cret!" not in answer.text


# ---- Login and sessions ----
def test_login_and_logout(server, amel):
    answer = server.post("/auth/login", json={"email": "Amel@Example.test", "password": PASSWORD})
    token = answer.json()["token"]
    headers = {"Authorization": f"Bearer {token}"}
    assert server.get("/me", headers=headers).status_code == 200
    assert server.post("/auth/logout", headers=headers).status_code == 204
    refused(server.get("/me", headers=headers), 401, "session_expired")
    assert amel.get("/me").status_code == 200  # the other phone stays signed in


def test_wrong_password_and_unknown_email_look_the_same(server, amel):
    wrong = server.post("/auth/login", json={"email": amel.email, "password": "wrong password"})
    unknown = server.post("/auth/login", json={"email": "nobody@example.test", "password": "wrong password"})
    refused(wrong, 401, "invalid_credentials")
    assert wrong.json() == unknown.json()


def test_account_is_locked_after_repeated_failures(server, amel):
    for _ in range(8):
        refused(server.post("/auth/login", json={"email": amel.email, "password": "guess"}), 401, "invalid_credentials")
    refused(server.post("/auth/login", json={"email": amel.email, "password": PASSWORD}), 429, "too_many_attempts")


def test_a_session_ends_after_its_time(amel, db_path):
    with sqlite3.connect(db_path) as con:
        con.execute("UPDATE auth_sessions SET expires_at = '2020-01-01 00:00:00'")
    refused(amel.get("/me"), 401, "session_expired")


def test_a_session_survives_a_server_restart(db_path):
    with make_client(db_path) as first:
        sign_in(first)
        header = first.headers["Authorization"]
    with make_client(db_path) as second:
        assert second.get("/me", headers={"Authorization": header}).status_code == 200


def test_changing_the_password_signs_the_other_phones_out(server, amel):
    other = server.post("/auth/login", json={"email": amel.email, "password": PASSWORD}).json()["token"]
    refused(amel.post("/auth/password", {"current_password": "nope", "new_password": "a new secret"}), 403, "wrong_password")
    amel.ok("POST", "/auth/password", {"current_password": PASSWORD, "new_password": "a new secret"})
    assert amel.get("/me").status_code == 200
    assert server.get("/me", headers={"Authorization": f"Bearer {other}"}).status_code == 401
    assert server.post("/auth/login", json={"email": amel.email, "password": PASSWORD}).status_code == 401
    assert server.post("/auth/login", json={"email": amel.email, "password": "a new secret"}).status_code == 200


def test_every_private_route_needs_a_session(server):
    """Read from the API itself, so a new route cannot be forgotten."""
    public = {
        ("GET", "/health"), ("GET", "/health/ready"), ("GET", "/listings"), ("GET", "/listings/{listing_id}"),
        ("GET", "/users/{user_id}"), ("GET", "/users/{user_id}/listings"), ("GET", "/users/{user_id}/reviews"),
        ("POST", "/auth/register"), ("POST", "/auth/login"), ("GET", "/auth/options"), ("POST", "/auth/google"),
        ("POST", "/auth/password/forgot"), ("POST", "/auth/password/reset"),
        ("GET", "/listings/{listing_id}/similar"), ("POST", "/auth/appeal"),
    }  # fmt: skip
    checked = 0
    for path, operations in server.get("/openapi.json").json()["paths"].items():
        for method in operations:
            if (method.upper(), path) in public:
                continue
            url = path
            for name in ("conversation_id", "offer_id", "reservation_id", "meeting_id", "handover_id", "listing_id", "user_id", "message_id", "report_id"):
                url = url.replace("{" + name + "}", "1")
            headers = {"content-length": "10"} if path == "/uploads/images" else {}
            answer = server.request(method.upper(), url, headers=headers)
            assert answer.status_code == 401, f"{method} {path} answered {answer.status_code}"
            checked += 1
    assert checked >= 30


# ---- Profiles ----
def test_i_can_edit_my_profile_and_others_see_it(server, amel):
    changes = {"display_name": "Amel B.", "username": "Amel_B", "wilaya_id": "ghardaia", "bio": "Books and lamps.", "language": "ar"}
    me = amel.ok("PATCH", "/me", changes)
    assert me["username"] == "amel_b" and me["language"] == "ar"
    public = server.get(f"/users/{amel.id}").json()
    assert (public["display_name"], public["wilaya_id"], public["bio"]) == ("Amel B.", "ghardaia", "Books and lamps.")


def test_a_public_profile_holds_nothing_private(server, amel):
    answer = server.get(f"/users/{amel.id}")
    assert amel.email not in answer.text
    assert {"email", "password_hash", "locked_until", "muted_channels", "language"}.isdisjoint(answer.json())


def test_a_username_belongs_to_one_person(server, amel):
    refused(Person(server, "Bilal").call("PATCH", "/me", json={"username": "amel"}), 409, "username_taken")


def test_unknown_profile(server):
    refused(server.get("/users/999"), 404, "not_found")


# ---- Closing an account ----
def test_closing_an_account_erases_personal_data(server, amel, valid_listing, db_path):
    bilal = Person(server, "Bilal")
    item = amel.publish(valid_listing)
    chat = bilal.open_chat(item["id"])
    bilal.ok("POST", f"/conversations/{chat}/messages", {"text": "Hello"})
    refused(amel.post("/me/delete", {"password": "wrong"}), 403, "wrong_password")
    amel.ok("POST", "/me/delete", {"password": PASSWORD})

    assert amel.get("/me").status_code == 401
    assert server.post("/auth/login", json={"email": amel.email, "password": PASSWORD}).status_code == 401
    assert server.get(f"/users/{amel.id}").status_code == 404
    assert server.get("/listings").json()["total"] == 0
    everything = " ".join(str(r) for r in rows(db_path, "SELECT * FROM users WHERE id = %d" % amel.id))
    assert "Amel" not in everything and "amel@" not in everything
    # The other person keeps the conversation but cannot write any more.
    assert bilal.ok("GET", f"/conversations/{chat}")["conversation"]["other"]["display_name"] == "Deleted account"
    refused(bilal.post(f"/conversations/{chat}/messages", {"text": "Still there?"}), 403, "account_closed")
    # The address can be used again.
    assert Person(server, "Amel").id != amel.id


# ---- Blocks, favourites, reports ----
def test_people_who_blocked_each_other_do_not_exist_for_each_other(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    item = amel.publish(valid_listing)
    chat = bilal.open_chat(item["id"])
    bilal.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    bilal.ok("PUT", f"/me/favourites/{item['id']}")
    amel.ok("PUT", f"/me/blocks/{bilal.id}")
    amel.ok("PUT", f"/me/blocks/{bilal.id}")
    assert [p["id"] for p in amel.ok("GET", "/me/blocks")] == [bilal.id]
    assert bilal.ok("GET", "/me/blocks") == []  # who blocked whom is not told
    for person, other in ((amel, bilal), (bilal, amel)):
        assert person.ok("GET", "/conversations") == []
        for method, path, body in (
            ("GET", f"/conversations/{chat}", None),
            ("POST", f"/conversations/{chat}/messages", {"text": "Hi"}),
            ("POST", f"/conversations/{chat}/offers", {"amount": 100}),
            ("POST", f"/conversations/{chat}/reservation", None),
            ("GET", f"/users/{other.id}", None),
            ("GET", f"/users/{other.id}/listings", None),
            ("GET", f"/users/{other.id}/reviews", None),
        ):
            refused(person.call(method, path, json=body), 404, "not_found")
    assert bilal.ok("GET", "/listings")["total"] == 0 and bilal.ok("GET", "/listings?q=coat")["total"] == 0
    refused(bilal.get(f"/listings/{item['id']}"), 404, "not_found")
    refused(bilal.post("/conversations", {"listing_id": item["id"]}), 403, "cannot_contact")
    refused(bilal.call("PUT", f"/me/favourites/{item['id']}"), 404, "not_found")
    assert bilal.ok("GET", "/me/favourites") == []
    # Everybody else, and the owner, still see it.
    assert Person(server, "Chahra").ok("GET", "/listings")["total"] == 1 == amel.ok("GET", "/listings")["total"]

    amel.ok("DELETE", f"/me/blocks/{bilal.id}")
    bilal.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi again"})
    assert len(amel.ok("GET", f"/conversations/{chat}")["messages"]) == 2
    assert bilal.ok("GET", "/listings")["total"] == 1 == len(bilal.ok("GET", "/me/favourites"))


def test_a_block_ends_the_deals_between_the_two(server, amel, valid_listing):
    bilal, chahra = Person(server, "Bilal"), Person(server, "Chahra")
    kept, asked, held = (amel.publish(valid_listing, title=t) for t in ("Kept", "Asked", "Held"))
    chahra.reserve(chahra.open_chat(kept["id"]))
    bilal.ask_for(bilal.open_chat(asked["id"]))
    bilal.reserve(bilal.open_chat(held["id"]))
    amel.ok("PUT", f"/me/blocks/{bilal.id}")
    assert [r["status"] for r in bilal.ok("GET", "/me/reservations")] == ["cancelled", "rejected"]
    assert {i["title"]: i["status"] for i in server.get("/listings").json()["items"]} == {
        "Kept": "reserved", "Asked": "active", "Held": "active",
    }  # fmt: skip
    # A cancelled reservation is news the buyer needs, even from somebody hidden.
    assert bilal.notifications()[:2] == ["reservation_cancelled", "reservation_rejected"]
    amel.ok("DELETE", f"/me/blocks/{bilal.id}")
    assert bilal.ok("GET", "/me/reservations")[0]["status"] == "cancelled"  # nothing starts again by itself


def test_unblocking_does_not_bring_back_a_deleted_conversation(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    chat = bilal.open_chat(amel.publish(valid_listing)["id"])
    bilal.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    amel.ok("DELETE", f"/conversations/{chat}")
    amel.ok("PUT", f"/me/blocks/{bilal.id}")
    amel.ok("DELETE", f"/me/blocks/{bilal.id}")
    assert amel.ok("GET", "/conversations") == [] and len(bilal.ok("GET", "/conversations")) == 1


def test_favourites_are_kept_and_announce_price_drops(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    item = amel.publish(valid_listing)
    bilal.ok("PUT", f"/me/favourites/{item['id']}")
    bilal.ok("PUT", f"/me/favourites/{item['id']}")
    assert [i["id"] for i in bilal.ok("GET", "/me/favourites")] == [item["id"]]
    assert server.get(f"/listings/{item['id']}").json()["favourite_count"] == 1
    amel.ok("PATCH", f"/listings/{item['id']}", {"price": 5000})
    assert bilal.notifications() == []
    amel.ok("PATCH", f"/listings/{item['id']}", {"price": 4000})
    assert bilal.notifications() == ["price_drop"]
    bilal.ok("DELETE", f"/me/favourites/{item['id']}")
    assert bilal.ok("GET", "/me/favourites") == []
    refused(bilal.call("PUT", "/me/favourites/999"), 404, "not_found")


def test_reports_are_private_to_their_author(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    item = amel.publish(valid_listing)
    sent = bilal.ok("POST", "/me/reports", {"target": "listing", "reason": "misleading", "listing_id": item["id"]})
    assert sent["status"] == "submitted" and sent["already_reported"] is False
    assert [r["id"] for r in bilal.ok("GET", "/me/reports")] == [sent["id"]]
    assert amel.ok("GET", "/me/reports") == []
    assert bilal.post("/me/reports", {"target": "person", "reason": "spam"}).status_code == 422
    refused(bilal.post("/me/reports", {"target": "person", "reason": "spam", "user_id": 999}), 404, "not_found")


# ---- Listings and their owner ----
def test_only_the_owner_changes_a_listing(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    item = amel.publish(valid_listing)
    path = f"/listings/{item['id']}"
    refused(bilal.call("PATCH", path, json={"price": 1}), 404, "not_found")
    refused(bilal.call("DELETE", path), 404, "not_found")
    changed = amel.ok("PATCH", path, {"title": "Camel coat", "price": 4500})
    assert (changed["title"], changed["price"], changed["description"]) == ("Camel coat", 4500, valid_listing["description"])
    assert amel.call("PATCH", path, json={"price": 0}).status_code == 422
    amel.ok("DELETE", path)
    assert server.get(path).status_code == 404
    assert amel.ok("GET", "/me/listings") == []


def test_somebody_elses_publish_key_does_not_return_their_listing(server, amel, valid_listing):
    bilal = Person(server, "Bilal")
    key = {"Idempotency-Key": "draft_shared01"}
    assert amel.post("/listings", valid_listing, headers=key).status_code == 201
    refused(bilal.post("/listings", valid_listing, headers=key), 409, "publish_key_taken")


def test_search_filters_on_the_server(server, amel, valid_listing):
    amel.publish(valid_listing, title="Red lamp", price=900, category_id="home", wilaya_id="oran")
    amel.publish(valid_listing, title="Blue lamp", price=2500, category_id="home", wilaya_id="alger")
    amel.publish(valid_listing, title="Phone 100%", price=30000, category_id="phones", wilaya_id="oran")

    def titles(**params):
        return [i["title"] for i in server.get("/listings", params=params).json()["items"]]

    assert titles(q="LAMP") == ["Blue lamp", "Red lamp"]
    assert titles(q="lamp", sort="price_low") == ["Red lamp", "Blue lamp"]
    assert titles(wilaya_id=["oran"], category_id=["home", "phones"], max_price=1000) == ["Red lamp"]
    assert titles(q="100%") == ["Phone 100%"]
    assert titles(q="%") == ["Phone 100%"]  # not a wildcard
    assert server.get("/listings", params={"q": "lamp", "limit": 1}).json()["total"] == 2
