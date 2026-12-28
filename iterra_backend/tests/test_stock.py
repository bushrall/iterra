"""Several units per listing: stock, reservations, sold out, new stock."""

import pytest
from sqlalchemy import text

from app.core.config import Settings, get_settings
from app.database import create_db_engine
from app.services import stock_service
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


def ask(person, chat, quantity):
    return person.post(f"/conversations/{chat}/reservation", {"quantity": quantity})


def request(person, listing, quantity):
    """A request for some units: its chat and the reservation."""
    chat = person.open_chat(listing["id"])
    answer = ask(person, chat, quantity)
    assert answer.status_code == 201, answer.text
    return chat, answer.json()["conversation"]["reservations"][-1]


def buy(seller, person, listing, quantity=1):
    chat, r = request(person, listing, quantity)
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    hand_over(seller, person, r)
    return chat


def hand_over(seller, person, r):
    code = seller.ok("POST", f"/reservations/{r['id']}/handover-code")["code"]
    return person.ok("POST", f"/reservations/{r['id']}/handover-confirm", {"code": code})


def figures(server, listing):
    """available, reserved, sold, status, availability: as anybody sees them."""
    v = server.get(f"/listings/{listing['id']}").json()
    assert v["quantity"] == v["available_quantity"] + v["reserved_quantity"] + v["sold_quantity"]
    return v["available_quantity"], v["reserved_quantity"], v["sold_quantity"], v["status"], v["availability"]


def set_stock(seller, listing, available, expected):
    return seller.call("PUT", f"/listings/{listing['id']}/stock", json={"available": available, "expected": expected})


# ---- Publishing ----
def test_one_unit_unless_the_seller_says_otherwise(server, seller, valid_listing):
    item = seller.publish(valid_listing)
    assert item["initial_quantity"] == item["quantity"] == item["available_quantity"] == 1
    assert figures(server, item) == (1, 0, 0, "active", "last_item")


def test_several_units_are_one_listing(server, seller, valid_listing):
    item = seller.publish(valid_listing, quantity=4)
    assert figures(server, item) == (4, 0, 0, "active", "few_left")
    assert server.get("/listings").json()["total"] == 1


@pytest.mark.parametrize("quantity", [0, -1, 1.5, "3", None, True, 1000])
def test_the_quantity_is_a_positive_whole_number(seller, valid_listing, quantity):
    assert seller.post("/listings", {**valid_listing, "quantity": quantity}).status_code == 422


# ---- What buyers are told ----
@pytest.mark.parametrize(
    ("quantity", "said"), [(1, "last_item"), (2, "few_left"), (5, "few_left"), (6, "available"), (999, "available")]
)
def test_thresholds(server, seller, valid_listing, quantity, said):
    assert figures(server, seller.publish(valid_listing, quantity=quantity))[4] == said


def test_the_threshold_is_a_setting(monkeypatch, server, seller, valid_listing):
    monkeypatch.setattr(stock_service, "get_settings", lambda: Settings(_env_file=None, few_left_max=2))
    assert figures(server, seller.publish(valid_listing, quantity=3))[4] == "available"
    assert get_settings().few_left_max == 5


# ---- The example of the specification ----
def test_five_units_sold_one_by_one(server, seller, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    expected = [(4, "few_left"), (3, "few_left"), (2, "few_left"), (1, "last_item"), (0, "sold_out")]
    for n, (left, said) in enumerate(expected, start=1):
        buy(seller, Person(server, f"Buyer{n}"), item)
        assert figures(server, item) == (left, 0, n, "active" if left else "sold", said)
    assert server.get("/listings").json()["total"] == 0  # no longer offered...
    assert server.get(f"/users/{seller.id}/listings").json()["items"][0]["status"] == "sold"  # ...but still seen
    assert server.get(f"/users/{seller.id}").json()["sold_count"] == 5


# ---- Reservations ----
def test_a_request_holds_nothing_and_its_answer_moves_the_stock(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    chat, r = request(buyer, item, 2)
    assert (r["quantity"], r["price"], r["status"]) == (2, 9600, "pending")
    assert figures(server, item) == (5, 0, 0, "active", "few_left")
    (seen,) = seller.ok("GET", "/me/reservation-requests")
    assert (seen["quantity"], seen["price"]) == (2, 9600)
    notice = seller.ok("GET", "/me/notifications")["items"][0]
    assert notice["params"]["title"] == "2 × Wool coat, camel" and notice["params"]["quantity"] == 2

    seller.ok("POST", f"/reservations/{r['id']}/accept")
    seller.ok("POST", f"/reservations/{r['id']}/accept")  # a retry holds nothing more
    assert figures(server, item) == (3, 2, 0, "active", "few_left")
    done = hand_over(seller, buyer, r)["conversation"]
    assert figures(server, item) == (3, 0, 2, "active", "few_left")
    assert done["completed_handover_id"] and done["listing"]["available_quantity"] == 3
    for person in (buyer, seller):
        (sale,) = person.ok("GET", "/me/handovers")
        assert (sale["quantity"], sale["price"]) == (2, 9600)


def test_rejecting_or_withdrawing_a_request_changes_no_stock(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=3)
    chat, r = request(buyer, item, 2)
    seller.ok("POST", f"/reservations/{r['id']}/reject")
    assert figures(server, item)[:3] == (3, 0, 0)
    _, r = request(buyer, item, 3)
    buyer.ok("POST", f"/reservations/{r['id']}/cancel")
    assert figures(server, item)[:3] == (3, 0, 0)


@pytest.mark.parametrize("who", ["buyer", "seller", "time"])
def test_a_confirmed_reservation_gives_its_units_back(server, seller, buyer, valid_listing, engine, who):
    item = seller.publish(valid_listing, quantity=3)
    chat, r = request(buyer, item, 3)
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    assert figures(server, item) == (0, 3, 0, "reserved", "reserved")
    if who == "time":
        make_due(engine, "reservations", r["id"])
        buyer.ok("GET", f"/conversations/{chat}")
    else:
        (buyer if who == "buyer" else seller).ok("POST", f"/reservations/{r['id']}/cancel")
    assert figures(server, item) == (3, 0, 0, "active", "few_left")


def test_a_lapsed_request_can_be_sent_again(server, seller, buyer, valid_listing, engine):
    item = seller.publish(valid_listing, quantity=2)
    chat, r = request(buyer, item, 2)
    make_due(engine, "reservations", r["id"])
    assert buyer.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][0]["status"] == "expired"
    refused(seller.post(f"/reservations/{r['id']}/accept"), 409, "reservation_expired")
    assert figures(server, item)[:3] == (2, 0, 0)
    assert ask(buyer, chat, 1).status_code == 201


@pytest.mark.parametrize("quantity", [0, -2, 1.5, "2"])
def test_only_whole_units_can_be_asked_for(seller, buyer, valid_listing, quantity):
    chat = buyer.open_chat(seller.publish(valid_listing, quantity=3)["id"])
    assert ask(buyer, chat, quantity).status_code == 422


def test_never_more_than_what_is_left(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=3)
    chat = buyer.open_chat(item["id"])
    answer = ask(buyer, chat, 4)
    refused(answer, 409, "not_enough_stock")
    assert answer.json()["available"] == 3
    assert ask(buyer, chat, 2).status_code == 201
    refused(ask(buyer, chat, 3), 409, "reservation_pending")  # not silently changed
    assert ask(buyer, chat, 2).status_code == 201  # the same one again
    assert len(buyer.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"]) == 1


def test_an_app_without_quantities_asks_for_one(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=3)
    assert buyer.reserve(buyer.open_chat(item["id"]))["quantity"] == 1
    assert figures(server, item)[:2] == (2, 1)


def test_accepting_closes_only_the_requests_that_no_longer_fit(server, seller, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    asked = {}
    for name, units in (("Three", 3), ("Two", 2), ("Four", 4), ("One", 1)):
        person = Person(server, name)
        asked[name] = (person, *request(person, item, units))
    seller.ok("POST", f"/reservations/{asked['Three'][2]['id']}/accept")

    def status(name):
        person, chat, _ = asked[name]
        return person.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][-1]["status"]

    assert [status(n) for n in asked] == ["active", "pending", "rejected", "pending"]
    person, chat, _ = asked["Four"]
    assert person.notifications()[0] == "reservation_not_enough"
    assert person.ok("GET", f"/conversations/{chat}")["messages"][-1]["event"] == "reservation_not_enough"
    seller.ok("POST", f"/reservations/{asked['Two'][2]['id']}/accept")
    assert status("One") == "rejected" and asked["One"][0].notifications()[0] == "reservation_unavailable"
    assert figures(server, item) == (0, 5, 0, "reserved", "reserved")
    # The last units handed over, one buyer after the other.
    hand_over(seller, asked["Three"][0], asked["Three"][2])
    assert figures(server, item) == (0, 2, 3, "reserved", "reserved")
    hand_over(seller, asked["Two"][0], asked["Two"][2])
    assert figures(server, item) == (0, 0, 5, "sold", "sold_out")


def test_the_agreed_price_is_for_one_unit_and_one_purchase(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    chat = buyer.open_chat(item["id"])
    offer = buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 4000})["conversation"]["offers"][0]
    seller.ok("POST", f"/offers/{offer['id']}/accept")
    r = ask(buyer, chat, 2).json()["conversation"]["reservations"][-1]
    assert r["price"] == 8000
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    refused(buyer.post(f"/conversations/{chat}/offers", {"amount": 10}), 409, "listing_reserved")
    first = hand_over(seller, buyer, r)["conversation"]["completed_handover_id"]
    buyer.ok("POST", f"/handovers/{first}/review", {"rating": 5})
    # The same buyer comes back, in the same conversation.
    view = ask(buyer, chat, 1).json()["conversation"]
    r = view["reservations"][-1]
    assert (r["price"], view["agreed_price"], view["completed_handover_id"]) == (4800, None, None)
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    view = hand_over(seller, buyer, r)["conversation"]
    assert view["completed_handover_id"] not in (None, first) and view["reviewed_by_me"] is False
    assert figures(server, item)[:3] == (2, 0, 3)


def test_a_total_no_database_column_can_hold(seller, buyer, valid_listing):
    chat = buyer.open_chat(seller.publish(valid_listing, price=100_000_000, quantity=30)["id"])
    refused(ask(buyer, chat, 21), 422, "total_too_high")
    assert ask(buyer, chat, 20).status_code == 201


# ---- The seller's stock ----
def test_adding_and_taking_away_units(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=2)
    changed = set_stock(seller, item, 6, 2).json()
    assert changed["listing"]["available_quantity"] == 6 and changed["listing"]["initial_quantity"] == 2
    _, r = request(buyer, item, 2)
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    # Reserved units are not the seller's to take: only what is left changes.
    assert set_stock(seller, item, 1, 4).status_code == 200
    assert figures(server, item)[:3] == (1, 2, 0)
    assert set_stock(seller, item, 0, 1).status_code == 200
    assert figures(server, item) == (0, 2, 0, "reserved", "reserved")
    hand_over(seller, buyer, r)
    assert figures(server, item) == (0, 0, 2, "sold", "sold_out")
    history = seller.ok("GET", f"/listings/{item['id']}/stock")["history"]
    assert [(m["kind"], m["units"], m["available"]) for m in history] == [
        ("sold", 2, 0), ("adjusted", -1, 0), ("adjusted", -3, 1), ("reserved", 2, 4), ("adjusted", 4, 6), ("published", 2, 2),
    ]  # fmt: skip


@pytest.mark.parametrize("available", [-1, 1.5, "4", 1000, None])
def test_an_impossible_stock(seller, valid_listing, available):
    assert set_stock(seller, seller.publish(valid_listing), available, 1).status_code == 422


def test_a_change_never_overwrites_another(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    _, r = request(buyer, item, 2)
    seller.ok("POST", f"/reservations/{r['id']}/accept")  # meanwhile, on another phone
    answer = set_stock(seller, item, 7, 5)
    refused(answer, 409, "stock_changed")
    assert answer.json()["available"] == 3 and figures(server, item)[:3] == (3, 2, 0)
    assert set_stock(seller, item, 7, 3).status_code == 200
    assert set_stock(seller, item, 7, 3).status_code == 200  # the answer was lost: sent again
    assert figures(server, item)[:3] == (7, 2, 0)


def test_taking_units_away_answers_the_requests_that_no_longer_fit(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    chat, _ = request(buyer, item, 3)
    set_stock(seller, item, 2, 5)
    assert buyer.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][-1]["status"] == "rejected"
    assert buyer.notifications()[0] == "reservation_not_enough"


def test_only_the_owner(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing)
    refused(set_stock(buyer, item, 9, 1), 404, "not_found")
    refused(buyer.get(f"/listings/{item['id']}/stock"), 404, "not_found")
    assert server.get(f"/listings/{item['id']}/stock").status_code == 401


# ---- Sold out, and back ----
def test_nothing_can_be_asked_of_a_sold_out_item_until_it_is_restocked(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing)
    late = Person(server, "Late")
    chat = late.open_chat(item["id"])
    buy(seller, buyer, item)
    assert figures(server, item) == (0, 0, 1, "sold", "sold_out")
    refused(ask(late, chat, 1), 409, "listing_sold")
    refused(late.post(f"/conversations/{chat}/offers", {"amount": 100}), 409, "listing_sold")
    refused(Person(server, "Later").post("/conversations", {"listing_id": item["id"]}), 409, "listing_sold")
    assert set_stock(seller, item, 2, 0).status_code == 200
    assert figures(server, item) == (2, 0, 1, "active", "few_left")
    assert server.get("/listings").json()["total"] == 1
    assert ask(late, chat, 2).status_code == 201


def test_sold_out_is_not_taken_down(server, seller, valid_listing):
    item = seller.publish(valid_listing, quantity=2)
    set_stock(seller, item, 0, 2)  # sold elsewhere
    assert figures(server, item) == (0, 0, 0, "sold", "sold_out")
    assert server.get(f"/users/{seller.id}").json()["sold_count"] == 0  # nobody bought it here
    seller.ok("DELETE", f"/listings/{item['id']}")
    refused(set_stock(seller, item, 3, 0), 404, "not_found")
    assert server.get(f"/listings/{item['id']}").status_code == 404


def test_taking_down_a_partly_sold_listing(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=3)
    chat, r = request(buyer, item, 1)
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    refused(seller.call("DELETE", f"/listings/{item['id']}"), 409, "listing_reserved")
    hand_over(seller, buyer, r)
    seller.ok("PATCH", f"/listings/{item['id']}", {"price": 4000})  # still for sale: still editable
    seller.ok("DELETE", f"/listings/{item['id']}")
    view = buyer.ok("GET", f"/conversations/{chat}")["conversation"]["listing"]
    assert (view["status"], view["availability"], view["available_quantity"]) == ("removed", "removed", 0)
    assert len(buyer.ok("GET", "/me/handovers")) == len(seller.ok("GET", "/me/handovers")) == 1


def test_blocking_and_closing_an_account_give_every_unit_back(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=5)
    other = Person(server, "Chahra")
    for person, units in ((buyer, 2), (other, 1)):
        _, r = request(person, item, units)
        seller.ok("POST", f"/reservations/{r['id']}/accept")
    assert figures(server, item)[:2] == (2, 3)
    seller.ok("PUT", f"/me/blocks/{buyer.id}")
    assert figures(server, item)[:2] == (4, 1)
    seller.ok("POST", "/me/delete", {"password": "correct horse 7"})
    assert other.ok("GET", "/me/reservations")[0]["status"] == "cancelled"


def test_the_figures_come_from_the_reservations(server, seller, buyer, valid_listing, engine):
    """Nothing but `quantity` is stored, so nothing can drift."""
    item = seller.publish(valid_listing, quantity=4)
    buy(seller, buyer, item, 3)
    with engine.connect() as conn:
        assert conn.execute(text("SELECT initial_quantity, quantity FROM listings")).one() == (4, 4)
        columns = {row[1] for row in conn.execute(text("PRAGMA table_info(listings)"))}
    assert not columns & {"available_quantity", "reserved_quantity", "sold_quantity"}
