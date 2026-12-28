"""Editing and deleting messages, and each person's own inbox."""

import pytest
from sqlalchemy import text

from app.database import create_db_engine
from tests.conftest import make_client
from tests.people import Person, refused


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        yield c


@pytest.fixture
def engine(db_path):
    engine = create_db_engine(f"sqlite:///{db_path}")
    yield engine
    engine.dispose()


@pytest.fixture
def seller(server):
    return Person(server, "Amel")


@pytest.fixture
def buyer(server):
    return Person(server, "Bilal")


@pytest.fixture
def chat(seller, buyer, valid_listing):
    return buyer.open_chat(seller.publish(valid_listing)["id"])


def say(person, chat, words) -> dict:
    return person.ok("POST", f"/conversations/{chat}/messages", {"text": words})["messages"][-1]


def texts(person, chat) -> list[str]:
    return [m["body"] for m in person.ok("GET", f"/conversations/{chat}")["messages"]]


def age(engine, message_id: int) -> None:
    with engine.begin() as conn:
        conn.execute(text("UPDATE messages SET created_at = '2020-01-01 00:00:00' WHERE id = :id"), {"id": message_id})


# ---- Editing ----
def test_editing_a_message(buyer, seller, chat, engine):
    sent = say(buyer, chat, "Is it stil here?")
    assert sent["editable_until"] and sent["deletable_until"] and sent["edited_at"] is None
    say(seller, chat, "Yes")
    known = seller.ok("GET", f"/conversations/{chat}")
    assert known["messages"][0]["editable_until"] is None  # not mine
    answer = buyer.ok("PATCH", f"/messages/{sent['id']}", {"text": "Is it still here?"})
    (changed,) = answer["changed"]
    assert changed["body"] == "Is it still here?" and changed["edited_at"]
    assert changed["created_at"] == sent["created_at"] and answer["messages"] == []

    # The other phone asks for what is new since what it has.
    last, revision = known["messages"][-1]["id"], known["conversation"]["revision"]
    news = seller.ok("GET", f"/conversations/{chat}?after_id={last}&after_revision={revision}")
    assert news["messages"] == [] and [m["body"] for m in news["changed"]] == ["Is it still here?"]
    later = news["conversation"]["revision"]
    assert seller.ok("GET", f"/conversations/{chat}?after_id={last}&after_revision={later}")["changed"] == []
    # The same text again is not an edit.
    buyer.ok("PATCH", f"/messages/{sent['id']}", {"text": "Is it still here?"})
    assert buyer.ok("GET", f"/conversations/{chat}")["conversation"]["revision"] == later


def test_who_may_edit_and_until_when(server, buyer, seller, chat, engine):
    sent = say(buyer, chat, "Hello")
    path = f"/messages/{sent['id']}"
    refused(seller.call("PATCH", path, json={"text": "I agree"}), 403, "not_your_message")
    refused(Person(server, "Chahra").call("PATCH", path, json={"text": "x"}), 404, "not_found")
    assert buyer.call("PATCH", path, json={"text": "  "}).status_code == 422
    age(engine, sent["id"])
    refused(buyer.call("PATCH", path, json={"text": "Bye"}), 409, "edit_too_late")
    offer = buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 100})["messages"][-1]
    refused(buyer.call("PATCH", f"/messages/{offer['id']}", json={"text": "x"}), 403, "not_a_message")
    refused(buyer.call("DELETE", f"/messages/{offer['id']}"), 403, "not_a_message")
    assert texts(seller, chat)[0] == "Hello"


# ---- Deleting ----
def test_deleting_for_me_leaves_the_other_copy(buyer, seller, chat):
    first, second = say(buyer, chat, "One"), say(seller, chat, "Two")
    for message in (first, second):  # mine, and one I received
        buyer.ok("DELETE", f"/messages/{message['id']}?for=me")
    buyer.ok("DELETE", f"/messages/{first['id']}?for=me")
    assert texts(buyer, chat) == [] and texts(seller, chat) == ["One", "Two"]
    (view,) = buyer.ok("GET", "/conversations")
    assert view["last_message"] is None and view["unread_count"] == 0


def test_deleting_for_everyone_erases_the_message(buyer, seller, chat, engine):
    sent = say(buyer, chat, "My number is 0550")
    seller.ok("PATCH", "/me", {"language": "fr"})
    refused(seller.call("DELETE", f"/messages/{sent['id']}?for=everyone"), 403, "not_your_message")
    answer = buyer.ok("DELETE", f"/messages/{sent['id']}?for=everyone")
    assert answer["changed"][0]["body"] == "This message was deleted" and answer["changed"][0]["deleted_at"]
    assert texts(seller, chat) == ["Ce message a été supprimé"]
    (view,) = seller.ok("GET", "/conversations")
    assert view["last_message"]["deleted_at"] and view["unread_count"] == 0
    with engine.connect() as conn:
        assert conn.execute(text("SELECT body FROM messages WHERE id = :i"), {"i": sent["id"]}).scalar_one() == ""
    # It cannot be brought back or changed, and deleting it again is harmless.
    refused(buyer.call("PATCH", f"/messages/{sent['id']}", json={"text": "back"}), 409, "message_deleted")
    buyer.ok("DELETE", f"/messages/{sent['id']}?for=everyone")


def test_a_deleted_photo_is_released(buyer, seller, chat, engine):
    url = "https://res.cloudinary.com/x/image/upload/v1/a.jpg"
    with engine.begin() as conn:
        conn.execute(
            text("INSERT INTO uploads (public_id, secure_url, owner_id, created_at) VALUES ('a', :u, :o, '2026-12-01')"),
            {"u": url, "o": buyer.id},
        )
    sent = buyer.ok("POST", f"/conversations/{chat}/messages", {"image_url": url})["messages"][-1]
    assert sent["editable_until"] is None and sent["deletable_until"]
    buyer.ok("DELETE", f"/messages/{sent['id']}?for=everyone")
    assert url not in seller.get(f"/conversations/{chat}").text
    with engine.connect() as conn:
        assert conn.execute(text("SELECT unused_since FROM uploads")).scalar_one()


def test_too_late_to_delete_for_everyone(buyer, chat, engine):
    sent = say(buyer, chat, "Hello")
    age(engine, sent["id"])
    refused(buyer.call("DELETE", f"/messages/{sent['id']}?for=everyone"), 409, "delete_too_late")
    buyer.ok("DELETE", f"/messages/{sent['id']}?for=me")
    assert buyer.call("DELETE", f"/messages/{sent['id']}?for=nobody").status_code == 422


# ---- Inbox ----
def test_deleting_a_conversation_is_personal(buyer, seller, chat):
    say(buyer, chat, "One")
    seller.ok("PATCH", f"/conversations/{chat}/state", {"pinned": True})
    for _ in range(2):
        seller.ok("DELETE", f"/conversations/{chat}")
    assert seller.ok("GET", "/conversations") == [] and seller.ok("GET", "/conversations") == []
    assert len(buyer.ok("GET", "/conversations")) == 1 and texts(buyer, chat) == ["One"]
    say(buyer, chat, "Two")  # a new message brings it back, without the old one
    (view,) = seller.ok("GET", "/conversations")
    assert view["unread_count"] == 1 and view["pinned"] is False and texts(seller, chat) == ["Two"]


def test_a_running_reservation_keeps_its_conversation(buyer, seller, chat):
    request = buyer.ask_for(chat)
    refused(seller.call("DELETE", f"/conversations/{chat}"), 409, "reservation_open")
    seller.ok("POST", f"/reservations/{request['id']}/reject")
    seller.ok("DELETE", f"/conversations/{chat}")


def test_pinned_conversations_come_first(buyer, seller, valid_listing):
    chats = [buyer.open_chat(seller.publish(valid_listing, title=f"Item {n}")["id"]) for n in range(4)]
    for c in chats:
        say(buyer, c, "Hi")
    order = lambda p: [v["id"] for v in p.ok("GET", "/conversations")]  # noqa: E731
    assert order(buyer) == chats[::-1]
    for c in (chats[0], chats[1]):
        assert buyer.ok("PATCH", f"/conversations/{c}/state", {"pinned": True})["pinned"] is True
    assert order(buyer) == [chats[1], chats[0], chats[3], chats[2]]
    assert order(seller) == chats[::-1]  # nobody else's business
    buyer.ok("PATCH", f"/conversations/{chats[0]}/state", {"pinned": False})
    assert order(buyer) == [chats[1], chats[3], chats[2], chats[0]]


def test_flags_are_kept_and_private(server, buyer, seller, chat):
    say(buyer, chat, "Hi")
    view = buyer.ok("PATCH", f"/conversations/{chat}/state", {"flagged": True})
    assert view["flagged"] and not view["pinned"]
    assert buyer.ok("GET", "/conversations")[0]["flagged"] and not seller.ok("GET", "/conversations")[0]["flagged"]
    assert not buyer.ok("PATCH", f"/conversations/{chat}/state", {"flagged": False})["flagged"]
    outsider = Person(server, "Chahra")
    refused(outsider.call("PATCH", f"/conversations/{chat}/state", json={"pinned": True}), 404, "not_found")
    refused(outsider.call("DELETE", f"/conversations/{chat}"), 404, "not_found")
