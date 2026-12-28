"""Chat, offers, reservations, meetings, handover and reviews between two people."""

import sqlite3
from datetime import datetime, timedelta, timezone

import pytest

from app.database import create_db_engine
from tests.conftest import make_client
from tests.people import Person, make_due, refused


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
def item(seller, valid_listing):
    return seller.publish(valid_listing)


@pytest.fixture
def chat(buyer, item):
    return buyer.open_chat(item["id"])


def offer(person, chat, amount, **extra):
    return person.ok("POST", f"/conversations/{chat}/offers", {"amount": amount, **extra})["conversation"]["offers"][-1]


def reserve(person, chat):
    return person.reserve(chat)


def hand_over(giver, receiver, reservation):
    code = giver.ok("POST", f"/reservations/{reservation['id']}/handover-code")["code"]
    return receiver.ok("POST", f"/reservations/{reservation['id']}/handover-confirm", {"code": code})


def other_code(code: str) -> str:
    return f"{(int(code) + 1) % 1_000_000:06d}"


def status_of(server, item):
    return server.get(f"/listings/{item['id']}").json()["status"]


# ---- Chat ----
def test_messages_reach_the_other_person(buyer, seller, chat):
    assert seller.ok("GET", "/conversations") == []  # nothing written yet
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "  Is it available?  "})
    (inbox,) = seller.ok("GET", "/conversations")
    assert inbox["id"] == chat and inbox["unread_count"] == 1
    assert inbox["other"]["display_name"] == "Bilal"
    assert inbox["last_message"]["body"] == "Is it available?"
    snapshot = seller.ok("GET", f"/conversations/{chat}")
    assert snapshot["messages"][0]["sender_id"] == buyer.id
    assert snapshot["messages"][0]["created_at"].endswith("Z")


def test_read_receipts(buyer, seller, chat):
    sent = buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hello"})["messages"][0]
    seller.ok("POST", f"/conversations/{chat}/read", {"message_id": sent["id"] + 1000})
    assert seller.ok("GET", "/conversations")[0]["unread_count"] == 0
    assert buyer.ok("GET", f"/conversations/{chat}")["conversation"]["other_read_id"] == sent["id"]
    # My own messages are never unread for me.
    assert buyer.ok("GET", "/conversations")[0]["unread_count"] == 0


def test_only_new_messages_are_sent_again(buyer, seller, chat):
    first = buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "One"})["messages"][0]
    seller.ok("POST", f"/conversations/{chat}/messages", {"text": "Two"})
    news = buyer.ok("GET", f"/conversations/{chat}", params={"after_id": first["id"]})["messages"]
    assert [m["body"] for m in news] == ["Two"]


def test_long_conversations_are_paged(buyer, chat):
    for n in range(103):
        buyer.ok("POST", f"/conversations/{chat}/messages", {"text": str(n)})
    page = buyer.ok("GET", f"/conversations/{chat}")
    assert len(page["messages"]) == 100 and page["has_older"] is True
    older = buyer.ok("GET", f"/conversations/{chat}", params={"before_id": page["messages"][0]["id"]})
    assert [m["body"] for m in older["messages"]] == ["0", "1", "2"] and older["has_older"] is False


def test_a_message_sent_twice_is_stored_once(buyer, chat):
    body = {"text": "Hello", "client_id": "message-0001"}
    first = buyer.ok("POST", f"/conversations/{chat}/messages", body)
    again = buyer.ok("POST", f"/conversations/{chat}/messages", body)
    assert again["messages"] == first["messages"]
    assert len(buyer.ok("GET", f"/conversations/{chat}")["messages"]) == 1


def test_opening_a_chat_twice_gives_the_same_one(buyer, item, chat):
    assert buyer.open_chat(item["id"]) == chat


@pytest.mark.parametrize("body", [{"text": ""}, {"text": "   "}, {}, {"text": "x" * 2001}, {"text": "a", "image_url": "https://x"}])
def test_invalid_message(buyer, chat, body):
    assert buyer.post(f"/conversations/{chat}/messages", body).status_code == 422


def test_i_cannot_buy_my_own_item(seller, item):
    refused(seller.post("/conversations", {"listing_id": item["id"]}), 422, "own_listing")
    refused(seller.post("/conversations", {"listing_id": 999}), 404, "not_found")


def test_verified_only_sellers(server, seller, buyer, item):
    seller.ok("PATCH", "/me", {"contact_policy": "verifiedOnly"})
    refused(buyer.post("/conversations", {"listing_id": item["id"]}), 403, "verified_only")


def test_outsiders_see_and_do_nothing(server, buyer, seller, chat):
    """A third person knows every id and still gets 404 everywhere."""
    pending = offer(buyer, chat, 4000)
    reservation = reserve(buyer, chat)
    when = (datetime.now(timezone.utc) + timedelta(hours=5)).isoformat()
    meeting = buyer.ok("POST", f"/reservations/{reservation['id']}/meetings", {"place": "Station", "starts_at": when})[
        "conversation"
    ]["meetings"][0]
    code = seller.ok("POST", f"/reservations/{reservation['id']}/handover-code")["code"]
    outsider = Person(server, "Nadir")
    attempts = [
        ("GET", f"/conversations/{chat}", None),
        ("POST", f"/conversations/{chat}/messages", {"text": "Hi"}),
        ("POST", f"/conversations/{chat}/read", {"message_id": 1}),
        ("POST", f"/conversations/{chat}/offers", {"amount": 10}),
        ("POST", f"/conversations/{chat}/reservation", None),
        ("POST", f"/offers/{pending['id']}/accept", None),
        ("POST", f"/offers/{pending['id']}/decline", None),
        ("POST", f"/offers/{pending['id']}/withdraw", None),
        ("POST", f"/offers/{pending['id']}/counter", {"amount": 10}),
        ("POST", f"/reservations/{reservation['id']}/cancel", None),
        ("POST", f"/reservations/{reservation['id']}/meetings", {"place": "Here", "starts_at": when}),
        ("POST", f"/meetings/{meeting['id']}/agree", None),
        ("POST", f"/reservations/{reservation['id']}/handover-code", None),
        ("POST", f"/reservations/{reservation['id']}/handover-confirm", {"code": code}),
    ]
    for method, path, body in attempts:
        refused(outsider.call(method, path, json=body), 404, "not_found")
    assert outsider.ok("GET", "/conversations") == []
    hand_over(seller, buyer, reservation)
    refused(outsider.post("/handovers/1/review", {"rating": 1}), 404, "not_found")


# ---- Offers ----
def test_accepting_an_offer(buyer, seller, chat):
    made = offer(buyer, chat, 4000)
    assert made["status"] == "pending"
    view = seller.ok("POST", f"/offers/{made['id']}/accept")["conversation"]
    assert view["offers"][0]["status"] == "accepted" and view["agreed_price"] == 4000
    # The same history on both phones.
    assert buyer.ok("GET", f"/conversations/{chat}")["messages"] == seller.ok("GET", f"/conversations/{chat}")["messages"]
    assert buyer.notifications() == ["offer_accepted"] and seller.notifications() == ["offer_received"]


def test_counteroffer_then_acceptance(buyer, seller, chat):
    first = offer(buyer, chat, 3000)
    view = seller.ok("POST", f"/offers/{first['id']}/counter", {"amount": 4200})["conversation"]
    assert [o["status"] for o in view["offers"]] == ["countered", "pending"]
    counter = view["offers"][1]
    assert counter["counter_to_id"] == first["id"] and counter["sender_id"] == seller.id
    refused(seller.post(f"/offers/{counter['id']}/accept"), 403, "own_offer")
    assert buyer.ok("POST", f"/offers/{counter['id']}/accept")["conversation"]["agreed_price"] == 4200
    assert buyer.notifications() == ["offer_countered"]


def test_declining_and_withdrawing(buyer, seller, chat):
    first = offer(buyer, chat, 3000)
    refused(buyer.post(f"/offers/{first['id']}/decline"), 403, "own_offer")
    seller.ok("POST", f"/offers/{first['id']}/decline")
    refused(seller.post(f"/offers/{first['id']}/accept"), 409, "offer_closed")
    second = offer(buyer, chat, 3500)
    refused(seller.post(f"/offers/{second['id']}/withdraw"), 403, "not_your_offer")
    buyer.ok("POST", f"/offers/{second['id']}/withdraw")
    refused(seller.post(f"/offers/{second['id']}/accept"), 409, "offer_closed")


def test_an_expired_offer_cannot_be_accepted(buyer, seller, chat, engine):
    made = offer(buyer, chat, 4000)
    make_due(engine, "offers", made["id"])
    for action, body in (("accept", None), ("decline", None), ("counter", {"amount": 10})):
        refused(seller.post(f"/offers/{made['id']}/{action}", body), 409, "offer_expired")
    snapshot = buyer.ok("GET", f"/conversations/{chat}")
    assert snapshot["conversation"]["offers"][0]["status"] == "expired"
    assert [m["event"] for m in snapshot["messages"]] == [None, "offer_expired"]  # announced once
    assert buyer.notifications() == ["offer_expired"]
    offer(buyer, chat, 4100)  # a new one is possible


def test_offer_values_are_checked_by_the_server(buyer, seller, item, chat):
    path = f"/conversations/{chat}/offers"
    for amount in (0, -5, "cheap", 10.5):
        assert buyer.post(path, {"amount": amount}).status_code == 422
    refused(buyer.post(path, {"amount": item["price"] + 1}), 422, "offer_too_high")
    offer(buyer, chat, 4000)
    refused(buyer.post(path, {"amount": 4100}), 409, "offer_pending")


def test_fixed_price_items_take_no_offers(buyer, seller, valid_listing):
    item = seller.publish(valid_listing, open_to_offers=False)
    refused(buyer.post(f"/conversations/{buyer.open_chat(item['id'])}/offers", {"amount": 100}), 409, "offers_not_accepted")


def test_repeating_an_action_changes_nothing(buyer, seller, chat):
    """The phone sends again when the answer was lost on the way."""
    made = offer(buyer, chat, 4000, client_id="offer-000001")
    assert offer(buyer, chat, 4000, client_id="offer-000001")["id"] == made["id"]
    seller.ok("POST", f"/offers/{made['id']}/accept")
    seller.ok("POST", f"/offers/{made['id']}/accept")
    reservation = reserve(buyer, chat)
    assert reserve(buyer, chat)["id"] == reservation["id"]
    seller.ok("POST", f"/reservations/{reservation['id']}/cancel")
    view = seller.ok("POST", f"/reservations/{reservation['id']}/cancel")
    assert [m["event"] or m["kind"] for m in view["messages"]] == [
        "offer", "offer_accepted", "reservation", "reservation_confirmed", "reservation_cancelled",
    ]  # fmt: skip


# ---- Reservations ----
def test_reserving_at_the_agreed_price(server, buyer, seller, item, chat):
    seller.ok("POST", f"/offers/{offer(buyer, chat, 4000)['id']}/accept")
    reservation = reserve(buyer, chat)
    assert reservation["price"] == 4000 and reservation["status"] == "active" and reservation["answered_at"]
    assert status_of(server, item) == "reserved"
    (mine,) = buyer.ok("GET", "/me/reservations")
    assert mine["listing"]["id"] == item["id"] and mine["meeting"] is None
    assert seller.ok("GET", "/me/reservations") == []
    assert seller.notifications()[0] == "reservation_requested"
    assert buyer.notifications()[0] == "reservation_confirmed"


def test_without_an_offer_the_asking_price_counts(buyer, item, chat):
    assert reserve(buyer, chat)["price"] == item["price"]


def test_an_item_is_reserved_by_one_buyer_only(server, buyer, seller, item, chat):
    second = Person(server, "Chahra")
    second_chat = second.open_chat(item["id"])
    pending = offer(second, second_chat, 4000)
    reserve(buyer, chat)
    refused(second.post(f"/conversations/{second_chat}/reservation"), 409, "listing_reserved")
    refused(seller.post(f"/offers/{pending['id']}/accept"), 409, "listing_reserved")
    refused(seller.call("PATCH", f"/listings/{item['id']}", json={"price": 1}), 409, "listing_reserved")
    refused(seller.call("DELETE", f"/listings/{item['id']}"), 409, "listing_reserved")


def test_the_database_itself_refuses_a_second_active_reservation(buyer, chat, item, db_path):
    reserve(buyer, chat)
    with sqlite3.connect(db_path) as con, pytest.raises(sqlite3.IntegrityError):
        con.execute(
            "INSERT INTO reservations (conversation_id, listing_id, buyer_id, price, status, created_at, expires_at)"
            " SELECT conversation_id, listing_id, buyer_id, price, status, created_at, expires_at FROM reservations"
        )


# ---- Requests: the seller decides ----
def test_a_request_holds_nothing_until_the_seller_accepts(server, buyer, seller, item, chat):
    request = buyer.ask_for(chat)
    assert request["status"] == "pending" and status_of(server, item) == "active"
    assert buyer.ask_for(chat)["id"] == request["id"]  # asked twice: one request
    for path in ("handover-code", "accept"):
        code = "seller_only" if path == "accept" else "reservation_pending"
        refused(buyer.post(f"/reservations/{request['id']}/{path}"), 403 if path == "accept" else 409, code)
    refused(buyer.post(f"/conversations/{chat}/offers", {"amount": 100}), 409, "reservation_pending")
    (waiting,) = seller.ok("GET", "/me/reservation-requests")
    assert (waiting["id"], waiting["buyer"]["display_name"], waiting["listing"]["id"]) == (request["id"], "Bilal", item["id"])
    assert waiting["created_at"] and waiting["price"] == item["price"] and buyer.email not in str(waiting)
    assert buyer.ok("GET", "/me/reservation-requests") == []

    view = seller.ok("POST", f"/reservations/{request['id']}/accept")["conversation"]
    assert view["reservations"][0]["status"] == "active" and view["listing"]["status"] == "reserved"
    seller.ok("POST", f"/reservations/{request['id']}/accept")  # sent again: nothing more
    refused(seller.post(f"/reservations/{request['id']}/reject"), 409, "reservation_closed")
    assert buyer.notifications() == ["reservation_confirmed"]


def test_accepting_one_request_answers_the_others(server, buyer, seller, item, chat):
    others = [Person(server, name) for name in ("Chahra", "Djamel")]
    chats = [o.open_chat(item["id"]) for o in others]
    requests = [o.ask_for(c) for o, c in zip(others, chats)]
    mine = buyer.ask_for(chat)
    assert [r["id"] for r in seller.ok("GET", "/me/reservation-requests")] == [r["id"] for r in (*requests, mine)]
    seller.ok("POST", f"/reservations/{mine['id']}/accept")
    for other, other_chat, request in zip(others, chats, requests):
        snapshot = other.ok("GET", f"/conversations/{other_chat}")
        assert snapshot["conversation"]["reservations"][0]["status"] == "rejected"
        assert snapshot["messages"][-1]["event"] == "reservation_unavailable"
        assert other.notifications() == ["reservation_unavailable"]
        refused(seller.post(f"/reservations/{request['id']}/accept"), 409, "reservation_closed")
    # Free again: they may ask again.
    seller.ok("POST", f"/reservations/{mine['id']}/cancel")
    assert others[0].ask_for(chats[0])["status"] == "pending"


def test_the_seller_rejects_a_request(server, buyer, seller, item, chat):
    request = buyer.ask_for(chat)
    refused(buyer.post(f"/reservations/{request['id']}/reject"), 403, "seller_only")
    refused(seller.post(f"/reservations/{request['id']}/cancel"), 403, "buyer_only")
    for _ in range(2):
        seller.ok("POST", f"/reservations/{request['id']}/reject")
    assert buyer.ok("GET", "/me/reservations")[0]["status"] == "rejected"
    assert buyer.notifications() == ["reservation_rejected"] and status_of(server, item) == "active"
    assert buyer.ask_for(chat)["id"] != request["id"]


def test_the_buyer_withdraws_a_request(server, buyer, seller, item, chat):
    request = buyer.ask_for(chat)
    buyer.ok("POST", f"/reservations/{request['id']}/cancel")
    refused(seller.post(f"/reservations/{request['id']}/accept"), 409, "reservation_closed")
    assert seller.notifications()[0] == "reservation_request_cancelled" and status_of(server, item) == "active"


def test_a_request_without_an_answer_lapses(server, buyer, seller, item, chat, engine):
    request = buyer.ask_for(chat)
    make_due(engine, "reservations", request["id"])
    refused(seller.post(f"/reservations/{request['id']}/accept"), 409, "reservation_expired")
    assert buyer.ok("GET", "/me/reservations")[0]["status"] == "expired"
    assert buyer.notifications() == ["reservation_request_expired"] and status_of(server, item) == "active"


def test_taking_an_item_down_closes_its_requests(buyer, seller, item, chat):
    buyer.ask_for(chat)
    seller.ok("DELETE", f"/listings/{item['id']}")
    assert buyer.ok("GET", "/me/reservations")[0]["status"] == "rejected"
    assert buyer.notifications() == ["reservation_unavailable"]


def test_outsiders_cannot_answer_a_request(server, buyer, seller, chat):
    request, outsider = buyer.ask_for(chat), Person(server, "Djamel")
    for action in ("accept", "reject", "cancel"):
        refused(outsider.post(f"/reservations/{request['id']}/{action}"), 404, "not_found")


def test_only_the_buyer_reserves(seller, chat):
    refused(seller.post(f"/conversations/{chat}/reservation"), 403, "buyer_only")


def test_an_expired_reservation_releases_the_item(server, buyer, seller, item, chat, engine):
    reservation = reserve(buyer, chat)
    make_due(engine, "reservations", reservation["id"])
    refused(buyer.post(f"/reservations/{reservation['id']}/handover-code"), 409, "reservation_expired")
    assert status_of(server, item) == "active"
    assert buyer.ok("GET", "/me/reservations")[0]["status"] == "expired"
    assert buyer.notifications()[0] == seller.notifications()[0] == "reservation_expired"
    second = Person(server, "Chahra")
    reserve(second, second.open_chat(item["id"]))


@pytest.mark.parametrize("who", ["buyer", "seller"])
def test_both_people_can_cancel(server, buyer, seller, item, chat, who):
    reservation = reserve(buyer, chat)
    person, other = (buyer, seller) if who == "buyer" else (seller, buyer)
    person.ok("POST", f"/reservations/{reservation['id']}/cancel")
    assert status_of(server, item) == "active"
    assert other.notifications()[0] == "reservation_cancelled"


def test_a_buyer_holds_at_most_five_items(buyer, seller, valid_listing):
    for n in range(5):
        reserve(buyer, buyer.open_chat(seller.publish(valid_listing, title=f"Item {n}")["id"]))
    sixth = buyer.open_chat(seller.publish(valid_listing)["id"])
    refused(buyer.post(f"/conversations/{sixth}/reservation"), 409, "too_many_reservations")


# ---- Meetings ----
def in_hours(n):
    return (datetime.now(timezone.utc) + timedelta(hours=n)).isoformat()


def test_agreeing_on_a_meeting_keeps_the_item_reserved_until_then(buyer, seller, chat):
    reservation = reserve(buyer, chat)
    path = f"/reservations/{reservation['id']}/meetings"
    first = buyer.ok("POST", path, {"place": "Tafourah station", "starts_at": in_hours(3)})["conversation"]["meetings"][0]
    refused(buyer.post(f"/meetings/{first['id']}/agree"), 403, "own_meeting")
    view = seller.ok("POST", path, {"place": "Bab Ezzouar mall", "starts_at": in_hours(48)})["conversation"]
    assert [m["status"] for m in view["meetings"]] == ["replaced", "pending"]
    view = buyer.ok("POST", f"/meetings/{view['meetings'][1]['id']}/agree")["conversation"]
    assert view["meetings"][1]["status"] == "agreed"
    assert view["reservations"][0]["expires_at"] > view["meetings"][1]["starts_at"]
    assert buyer.ok("GET", "/me/reservations")[0]["meeting"]["place"] == "Bab Ezzouar mall"
    assert buyer.notifications()[0] == "meeting_suggested" and seller.notifications()[0] == "meeting_agreed"


def test_meeting_times_are_checked(buyer, seller, chat):
    path = f"/reservations/{reserve(buyer, chat)['id']}/meetings"
    refused(buyer.post(path, {"place": "Station", "starts_at": in_hours(-1)}), 422, "meeting_in_the_past")
    refused(buyer.post(path, {"place": "Station", "starts_at": in_hours(24 * 8)}), 422, "meeting_too_far")
    assert buyer.post(path, {"place": "Station", "starts_at": "2030-01-01T10:00:00"}).status_code == 422
    meeting = buyer.ok("POST", path, {"place": "Station", "starts_at": in_hours(2)})["conversation"]["meetings"][0]
    assert seller.ok("POST", f"/meetings/{meeting['id']}/decline")["conversation"]["meetings"][0]["status"] == "declined"


# ---- Handover ----
def test_the_code_completes_the_sale_once(server, buyer, seller, item, chat, db_path):
    reservation = reserve(buyer, chat)
    path = f"/reservations/{reservation['id']}/handover-confirm"
    refused(buyer.post(path, {"code": "123456"}), 409, "no_code")
    issued = seller.ok("POST", f"/reservations/{reservation['id']}/handover-code")
    assert len(issued["code"]) == 6 and issued["attempts"] == 3
    refused(seller.post(path, {"code": issued["code"]}), 403, "own_code")
    view = buyer.ok("GET", f"/conversations/{chat}")
    assert view["conversation"]["handover"]["issued_by_id"] == seller.id
    assert issued["code"] not in str(view)  # the other person has to be told it
    with sqlite3.connect(db_path) as con:
        assert issued["code"] not in str(con.execute("SELECT * FROM handovers").fetchall())

    view = buyer.ok("POST", path, {"code": issued["code"]})["conversation"]
    assert view["reservations"][0]["status"] == "completed" and view["completed_handover_id"]
    assert seller.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][0]["status"] == "completed"
    assert status_of(server, item) == "sold"
    assert server.get("/listings").json()["total"] == 0
    refused(buyer.post(path, {"code": issued["code"]}), 409, "handover_completed")
    refused(seller.post(f"/reservations/{reservation['id']}/handover-code"), 409, "reservation_closed")
    for person in (buyer, seller):
        (sale,) = person.ok("GET", "/me/handovers")
        assert (sale["buyer"]["id"], sale["seller"]["id"], sale["price"]) == (buyer.id, seller.id, item["price"])
        assert person.notifications()[0] == "handover_completed"
        assert person.ok("GET", "/me")["handover_count"] == 1


def test_the_buyer_may_show_the_code_instead(buyer, seller, chat):
    assert hand_over(buyer, seller, reserve(buyer, chat))["conversation"]["completed_handover_id"]


def test_three_wrong_codes_lock_the_code(buyer, seller, chat):
    reservation = reserve(buyer, chat)
    code = seller.ok("POST", f"/reservations/{reservation['id']}/handover-code")["code"]
    path = f"/reservations/{reservation['id']}/handover-confirm"
    for left in (2, 1):
        answer = buyer.post(path, {"code": other_code(code)})
        refused(answer, 422, "wrong_code")
        assert answer.json()["attempts_left"] == left
    refused(buyer.post(path, {"code": other_code(code)}), 409, "code_locked")
    refused(buyer.post(path, {"code": code}), 409, "code_locked")  # the right one comes too late
    hand_over(seller, buyer, reservation)


def test_an_expired_or_replaced_code_does_not_work(buyer, seller, chat, engine):
    reservation = reserve(buyer, chat)
    path = f"/reservations/{reservation['id']}/handover"
    code = seller.ok("POST", f"{path}-code")["code"]
    make_due(engine, "handovers", 1, "code_expires_at")
    refused(buyer.post(f"{path}-confirm", {"code": code}), 409, "code_expired")
    new = seller.ok("POST", f"{path}-code")["code"]
    if new != code:
        refused(buyer.post(f"{path}-confirm", {"code": code}), 422, "wrong_code")
    buyer.ok("POST", f"{path}-confirm", {"code": new})


def test_a_sale_closes_the_other_negotiations(server, buyer, seller, item, chat):
    second = Person(server, "Chahra")
    second_chat = second.open_chat(item["id"])
    pending = offer(second, second_chat, 4000)
    hand_over(seller, buyer, reserve(buyer, chat))
    snapshot = second.ok("GET", f"/conversations/{second_chat}")
    assert snapshot["conversation"]["offers"][0]["status"] == "expired"
    assert snapshot["messages"][-1]["event"] == "listing_sold"
    refused(seller.post(f"/offers/{pending['id']}/accept"), 409, "offer_expired")
    refused(second.post(f"/conversations/{second_chat}/reservation"), 409, "listing_sold")


# ---- Reviews ----
def test_reviews_after_a_handover(server, buyer, seller, chat):
    reservation = reserve(buyer, chat)
    refused(buyer.post("/handovers/1/review", {"rating": 5}), 404, "not_found")
    seller.ok("POST", f"/reservations/{reservation['id']}/handover-code")
    refused(buyer.post("/handovers/1/review", {"rating": 5}), 409, "handover_not_completed")
    handover = hand_over(seller, buyer, reservation)["conversation"]["completed_handover_id"]
    path = f"/handovers/{handover}/review"
    for rating in (0, 6, "five"):
        assert buyer.post(path, {"rating": rating}).status_code == 422
    buyer.ok("POST", path, {"rating": 5, "comment": "Exactly as described."})
    refused(buyer.post(path, {"rating": 1}), 409, "already_reviewed")
    seller.ok("POST", path, {"rating": 4})
    profile = server.get(f"/users/{seller.id}").json()
    assert (profile["rating"], profile["review_count"], profile["rating_counts"]["5"]) == (5.0, 1, 1)
    (review,) = server.get(f"/users/{seller.id}/reviews").json()
    assert (review["author"]["id"], review["comment"], review["item_title"]) == (buyer.id, "Exactly as described.", "Wool coat, camel")
    assert server.get(f"/users/{buyer.id}").json()["rating"] == 4.0
    assert buyer.ok("GET", "/me/handovers")[0]["reviewed_by_me"] is True
    assert seller.notifications()[0] == "review_received"
