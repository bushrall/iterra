"""Sizes and colors: each combination has its own units."""

import pytest
from sqlalchemy import text

from app.database import create_db_engine
from app.services.expiry_service import ExpiryService
from tests.conftest import make_client
from tests.people import Person, make_due, refused
from tests.shared import same, things, variant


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
def shirt(seller, valid_listing):
    """The example of the specification: black in M and L, white in M."""
    return seller.publish(
        valid_listing,
        title="T-shirt",
        attributes=things("Tops", item="T-shirt"),
        variants=[variant("M", "Black", 3), variant("L", "Black", 2), variant("M", "White", 1), variant("L", "White", 0)],
    )


def pick(listing, size, color):
    (found,) = [v for v in listing["variants"] if (v["size"]["en"], v["color"]["en"]) == (size, color)]
    return found


def look(server, listing):
    return server.get(f"/listings/{listing['id']}").json()


def ask(person, listing, size, color, quantity=1):
    chat = person.open_chat(listing["id"])
    answer = person.post(
        f"/conversations/{chat}/reservation", {"quantity": quantity, "variant_id": pick(listing, size, color)["id"]}
    )
    return chat, answer


def accepted(seller, person, listing, size, color, quantity=1):
    chat, answer = ask(person, listing, size, color, quantity)
    assert answer.status_code == 201, answer.text
    r = answer.json()["conversation"]["reservations"][-1]
    seller.ok("POST", f"/reservations/{r['id']}/accept")
    return chat, r


def left(server, listing):
    return {(v["size"]["en"], v["color"]["en"]): v["available_quantity"] for v in look(server, listing)["variants"]}


# ---- Publishing ----
def test_each_combination_has_its_own_units(server, shirt):
    assert left(server, shirt) == {("M", "Black"): 3, ("L", "Black"): 2, ("M", "White"): 1, ("L", "White"): 0}
    assert (shirt["quantity"], shirt["available_quantity"], shirt["status"]) == (6, 6, "active")
    assert pick(shirt, "L", "White")["availability"] == "sold_out"
    assert pick(shirt, "M", "White")["availability"] == "last_item"


def test_a_listing_without_choices_is_as_before(server, seller, buyer, valid_listing):
    item = seller.publish(valid_listing, quantity=2)
    assert item["variants"] == []
    buyer.reserve(buyer.open_chat(item["id"]))
    assert look(server, item)["available_quantity"] == 1


@pytest.mark.parametrize(
    "variants",
    [
        [variant("M", "Black"), variant("m ", "black")],  # the same twice
        [variant("M", "Black"), variant("L")],  # a color for some only
        [variant()],
        [variant(" ")],
        [variant("M", quantity=0)],  # nothing at all in stock
        [variant("M", quantity=-1)],
        [variant("M", quantity=1000)],
        [variant(f"S{n}") for n in range(61)],
    ],
)
def test_nonsense_is_refused(seller, valid_listing, variants):
    assert seller.post("/listings", {**valid_listing, "variants": variants}).status_code == 422


def test_only_sizes_or_only_colors(server, seller, buyer, valid_listing):
    shoes = seller.publish(valid_listing, category_id="shoes", variants=[variant("42", quantity=1), variant("43", quantity=1)])
    assert shoes["variants"][0]["color"] is None
    chat = buyer.open_chat(shoes["id"])
    buyer.ok("POST", f"/conversations/{chat}/reservation", {"variant_id": shoes["variants"][1]["id"]})
    bags = seller.publish(valid_listing, category_id="acc", variants=[variant(color="Red")])
    assert bags["variants"][0]["size"] is None


# ---- Choosing ----
def test_the_buyer_must_choose_one_that_exists_and_is_left(seller, buyer, shirt, valid_listing):
    chat = buyer.open_chat(shirt["id"])
    path = f"/conversations/{chat}/reservation"
    refused(buyer.post(path, {"quantity": 1}), 422, "variant_required")
    other = seller.publish(valid_listing, variants=[variant("XL")])
    refused(buyer.post(path, {"variant_id": other["variants"][0]["id"]}), 404, "not_found")
    assert buyer.post(path, {"variant_id": pick(shirt, "L", "White")["id"]}).status_code == 409
    assert buyer.post(path, {"variant_id": pick(shirt, "M", "White")["id"], "quantity": 2}).status_code in (409, 422)


def test_a_plain_listing_has_no_variant(seller, buyer, valid_listing, shirt):
    item = seller.publish(valid_listing)
    chat = buyer.open_chat(item["id"])
    refused(
        buyer.post(f"/conversations/{chat}/reservation", {"variant_id": shirt["variants"][0]["id"]}), 404, "not_found"
    )


def test_the_seller_sees_exactly_what_is_asked(server, seller, buyer, shirt):
    chat, answer = ask(buyer, shirt, "M", "Black", 2)
    assert answer.status_code == 201
    (request,) = seller.ok("GET", "/me/reservation-requests")
    assert (request["variant"]["size"]["en"], request["variant"]["color"]["en"], request["quantity"]) == ("M", "Black", 2)
    r = seller.ok("GET", f"/conversations/{chat}")["conversation"]["reservations"][-1]
    assert r["variant"]["size"]["en"] == "M"
    (told,) = [n for n in seller.ok("GET", "/me/notifications")["items"] if n["kind"] == "reservation_requested"]
    assert told["params"]["variant"]["color"]["en"] == "Black" and told["params"]["quantity"] == 2
    assert left(server, shirt)[("M", "Black")] == 3  # a request holds nothing


# ---- The stock ----
def test_accepting_touches_only_that_combination(server, seller, buyer, shirt):
    accepted(seller, buyer, shirt, "M", "Black", 2)
    assert left(server, shirt) == {("M", "Black"): 1, ("L", "Black"): 2, ("M", "White"): 1, ("L", "White"): 0}
    now = look(server, shirt)
    assert (now["available_quantity"], now["reserved_quantity"]) == (4, 2)
    assert pick(now, "M", "Black")["reserved_quantity"] == 2


def test_a_full_combination_closes_only_its_own_requests(server, seller, buyer, shirt):
    chahra, dina = Person(server, "Chahra"), Person(server, "Dina")
    same_one, _ = ask(chahra, shirt, "M", "White")
    another, _ = ask(dina, shirt, "M", "Black")
    accepted(seller, buyer, shirt, "M", "White")
    state = lambda p, c: p.ok("GET", f"/conversations/{c}")["conversation"]["reservations"][-1]["status"]  # noqa: E731
    assert (state(chahra, same_one), state(dina, another)) == ("rejected", "pending")
    assert "reservation_unavailable" in chahra.notifications()


@pytest.mark.parametrize("ending", ["cancel", "release", "expire"])
def test_released_units_return_to_the_same_combination(server, seller, buyer, shirt, engine, ending):
    _, r = accepted(seller, buyer, shirt, "M", "White")
    assert left(server, shirt)[("M", "White")] == 0
    if ending == "cancel":
        buyer.ok("POST", f"/reservations/{r['id']}/cancel")
    elif ending == "release":
        seller.ok("POST", f"/reservations/{r['id']}/cancel")
    else:
        make_due(engine, "reservations", r["id"])
        from sqlalchemy.orm import Session

        with Session(engine) as db:
            ExpiryService(db).run()
    assert left(server, shirt) == {("M", "Black"): 3, ("L", "Black"): 2, ("M", "White"): 1, ("L", "White"): 0}


def test_a_rejected_request_changes_nothing(server, seller, buyer, shirt):
    before = left(server, shirt)
    _, answer = ask(buyer, shirt, "M", "Black", 3)
    seller.ok("POST", f"/reservations/{answer.json()['conversation']['reservations'][-1]['id']}/reject")
    assert left(server, shirt) == before


def test_one_after_the_other_until_everything_is_sold(server, seller, valid_listing):
    item = seller.publish(valid_listing, variants=[variant("M"), variant("L")])
    for n, (size, status) in enumerate((("M", "active"), ("L", "sold"))):
        person = Person(server, f"Buyer{n}")
        chat = person.open_chat(item["id"])
        (v,) = [v for v in item["variants"] if v["size"]["en"] == size]
        r = person.ok("POST", f"/conversations/{chat}/reservation", {"variant_id": v["id"]})["conversation"]["reservations"][-1]
        seller.ok("POST", f"/reservations/{r['id']}/accept")
        code = seller.ok("POST", f"/reservations/{r['id']}/handover-code")["code"]
        person.ok("POST", f"/reservations/{r['id']}/handover-confirm", {"code": code})
        now = look(server, item)
        assert now["status"] == status
        assert {x["size"]["en"]: x["availability"] for x in now["variants"]}[size] == "sold_out"
        (deal,) = person.ok("GET", "/me/handovers")
        assert deal["variant"]["size"]["en"] == size


def test_the_seller_changes_one_combination(server, seller, buyer, shirt):
    v = pick(shirt, "L", "White")["id"]
    path = f"/listings/{shirt['id']}/stock"
    refused(seller.call("PUT", path, json={"available": 5, "expected": 6}), 422, "variant_required")
    refused(seller.call("PUT", path, json={"available": 5, "expected": 1, "variant_id": v}), 409, "stock_changed")
    seller.ok("PUT", path, {"available": 5, "expected": 0, "variant_id": v})
    assert left(server, shirt)[("L", "White")] == 5 and look(server, shirt)["available_quantity"] == 11
    assert not buyer.call("PUT", path, json={"available": 0, "expected": 5, "variant_id": v}).is_success
    assert seller.ok("GET", path)["history"][0]["variant_id"] == v


def test_adding_a_combination_later(server, seller, buyer, shirt, valid_listing):
    path = f"/listings/{shirt['id']}/variants"
    assert not buyer.post(path, variant("S", "Black", 1)).is_success
    seller.ok("POST", path, variant("S", "Black", 4))
    assert left(server, shirt)[("S", "Black")] == 4 and look(server, shirt)["available_quantity"] == 10
    assert not seller.post(path, variant("s", "BLACK", 4)).is_success  # already there
    assert not seller.post(path, variant("S", None, 4)).is_success  # needs a color like the others
    plain = seller.publish(valid_listing)
    assert not seller.post(f"/listings/{plain['id']}/variants", variant("S")).is_success


def test_the_database_itself_refuses_a_negative_stock(engine, shirt):
    with pytest.raises(Exception, match="ck_listing_variants_quantity"), engine.begin() as conn:
        conn.execute(text("UPDATE listing_variants SET quantity = -1"))


def test_labels_stay_in_three_languages(server, seller, valid_listing):
    red = {"en": "Red", "fr": "Rouge", "ar": "أحمر"}
    item = seller.publish(valid_listing, variants=[{"color": red, "size": same("M"), "quantity": 1}])
    assert look(server, item)["variants"][0]["color"] == red
