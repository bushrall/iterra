"""Many requests at the same instant, on PostgreSQL (the deployed database).

SQLite lets one writer in at a time, so real races only exist here. Needs
ITERRA_TEST_POSTGRES_URL, like the PostgreSQL tests of test_migrations.py.
"""

from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

import pytest
from sqlalchemy import text

from app.core.config import Settings
from app.database import create_db_engine
from tests.people import Person
from tests.shared import variant
from tests.test_migrations import client_on, needs_postgres, postgres_url, upgrade  # noqa: F401

pytestmark = needs_postgres


@pytest.fixture
def pg(postgres_url):  # noqa: F811
    upgrade(postgres_url)
    settings = Settings(_env_file=None, database_pool_size=15, database_max_overflow=5)
    engine = create_db_engine(postgres_url, settings=settings)
    try:
        with client_on(engine) as server:
            yield server, engine
    finally:
        engine.dispose()


def together(actions):
    """Runs the calls in parallel, released at the same moment."""
    barrier = Barrier(len(actions))

    def run(action):
        barrier.wait()
        return action()

    with ThreadPoolExecutor(len(actions)) as pool:
        return list(pool.map(run, actions))


def codes(answers):
    return sorted((a.status_code, a.json().get("code") if a.content else None) for a in answers)


def test_ten_requests_accepted_at_the_same_time(pg, valid_listing):
    """The seller taps everywhere at once, on several phones: one buyer wins."""
    server, engine = pg
    seller = Person(server, "Amel")
    item = seller.publish(valid_listing)
    buyers = [Person(server, f"Buyer{n}") for n in range(10)]
    chats = [b.open_chat(item["id"]) for b in buyers]
    asked = together([lambda b=b, c=c: b.post(f"/conversations/{c}/reservation") for b, c in zip(buyers, chats)])
    assert codes(asked) == [(201, None)] * 10
    ids = [a.json()["conversation"]["reservations"][0]["id"] for a in asked]
    answers = together([lambda r=r: seller.post(f"/reservations/{r}/accept") for r in ids])
    assert codes(answers)[0] == (200, None) and all(c == (409, "reservation_closed") for c in codes(answers)[1:])
    with engine.connect() as conn:
        rows = dict(conn.execute(text("SELECT status, count(*) FROM reservations GROUP BY status")).all())
    assert rows == {"active": 1, "rejected": 9}
    assert sum(b.notifications() == ["reservation_confirmed"] for b in buyers) == 1
    assert sum(b.notifications() == ["reservation_unavailable"] for b in buyers) == 9


def test_accept_and_cancel_at_the_same_time(pg, valid_listing):
    server, _ = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chat = buyer.open_chat(seller.publish(valid_listing)["id"])
    for _ in range(4):
        request = buyer.ask_for(chat)["id"]
        together([lambda: seller.post(f"/reservations/{request}/accept"), lambda: buyer.post(f"/reservations/{request}/cancel")])
        view = buyer.ok("GET", f"/conversations/{chat}")["conversation"]
        # Whoever came first, the buyer's last word is respected and the item is free.
        assert view["reservations"][-1]["status"] == "cancelled" and view["listing"]["status"] == "active"


def test_the_same_request_sent_many_times(pg, valid_listing):
    server, engine = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chat = buyer.open_chat(seller.publish(valid_listing)["id"])
    assert codes(together([lambda: buyer.post(f"/conversations/{chat}/reservation")] * 6)) == [(201, None)] * 6
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM reservations")).scalar_one() == 1


def test_accept_and_withdraw_at_the_same_time(pg, valid_listing):
    server, _ = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chat = buyer.open_chat(seller.publish(valid_listing)["id"])
    for n in range(5):
        view = buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 1000 + n})
        offer = view["conversation"]["offers"][-1]["id"]
        answers = together(
            [lambda: seller.post(f"/offers/{offer}/accept"), lambda: buyer.post(f"/offers/{offer}/withdraw")]
        )
        assert codes(answers) == [(200, None), (409, "offer_closed")]


def test_the_same_code_typed_many_times_sells_once(pg, valid_listing):
    server, engine = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chat = buyer.open_chat(seller.publish(valid_listing)["id"])
    reservation = buyer.reserve(chat)["id"]
    code = seller.ok("POST", f"/reservations/{reservation}/handover-code")["code"]
    path = f"/reservations/{reservation}/handover-confirm"
    answers = together([lambda: buyer.post(path, {"code": code})] * 6)
    assert codes(answers) == [(200, None)] + [(409, "handover_completed")] * 5
    assert buyer.ok("GET", "/me")["handover_count"] == 1
    assert codes(together([lambda: buyer.post("/handovers/1/review", {"rating": 5})] * 6)) == [(201, None)] + [
        (409, "already_reviewed")
    ] * 5


def test_wrong_codes_in_parallel_do_not_get_extra_attempts(pg, valid_listing):
    server, _ = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chat = buyer.open_chat(seller.publish(valid_listing)["id"])
    reservation = buyer.reserve(chat)["id"]
    code = seller.ok("POST", f"/reservations/{reservation}/handover-code")["code"]
    wrong = f"{(int(code) + 1) % 1_000_000:06d}"
    answers = together([lambda: buyer.post(f"/reservations/{reservation}/handover-confirm", {"code": wrong})] * 10)
    assert codes(answers).count((422, "wrong_code")) == 2
    assert codes(answers).count((409, "code_locked")) == 8


def test_the_same_requests_twice_at_once(pg, valid_listing):
    server, engine = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    key = {"Idempotency-Key": "draft_parallel1"}
    body = {**valid_listing, "open_to_offers": True}
    published = together([lambda: seller.post("/listings", body, headers=key)] * 5)
    (item,) = {a.json()["id"] for a in published}
    opened = together([lambda: buyer.post("/conversations", {"listing_id": item})] * 5)
    assert len({a.json()["conversation"]["id"] for a in opened}) == 1
    chat = opened[0].json()["conversation"]["id"]
    message = {"text": "Hello", "client_id": "message-0001"}
    together([lambda: buyer.post(f"/conversations/{chat}/messages", message)] * 5)
    offer = {"amount": 1000, "client_id": "offer-000001"}
    assert codes(together([lambda: buyer.post(f"/conversations/{chat}/offers", offer)] * 5)) == [(201, None)] * 5
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM messages")).scalar_one() == 2
        assert conn.execute(text("SELECT count(*) FROM offers")).scalar_one() == 1


def test_the_same_email_registered_twice_at_once(pg):
    server, _ = pg
    body = {"email": "a@example.test", "password": "correct horse 7", "display_name": "Amel"}
    answers = together([lambda: server.post("/auth/register", json=body)] * 6)
    assert codes(answers) == [(201, None)] + [(409, "email_taken")] * 5


def test_opposite_actions_on_many_items_do_not_deadlock(pg, valid_listing):
    server, _ = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    chats = [buyer.open_chat(seller.publish(valid_listing, title=f"Item {n}")["id"]) for n in range(4)]
    actions = []
    for chat in chats:
        actions += [
            lambda c=chat: buyer.post(f"/conversations/{c}/reservation"),
            lambda c=chat: seller.post(f"/conversations/{c}/messages", {"text": "Hi"}),
            lambda c=chat: buyer.post(f"/conversations/{c}/offers", {"amount": 500}),
        ]
    assert all(a.status_code in (201, 409) for a in together(actions))


# ---- Stock ----
def test_simultaneous_requests_never_oversell(pg, valid_listing):
    """Eight buyers want 2 of 5 units and the seller accepts them all at once."""
    server, engine = pg
    seller = Person(server, "Amel")
    item = seller.publish(valid_listing, quantity=5)["id"]
    buyers = [Person(server, f"Buyer{n}") for n in range(8)]
    chats = [b.open_chat(item) for b in buyers]
    asked = together(
        [lambda b=b, c=c: b.post(f"/conversations/{c}/reservation", {"quantity": 2}) for b, c in zip(buyers, chats)]
    )
    assert codes(asked) == [(201, None)] * 8
    ids = [a.json()["conversation"]["reservations"][0]["id"] for a in asked]
    answers = together([lambda r=r: seller.post(f"/reservations/{r}/accept") for r in ids])
    assert codes(answers) == [(200, None)] * 2 + [(409, "reservation_closed")] * 6
    view = server.get(f"/listings/{item}").json()
    assert (view["available_quantity"], view["reserved_quantity"], view["status"]) == (1, 4, "active")
    with engine.connect() as conn:
        rows = dict(conn.execute(text("SELECT status, sum(quantity) FROM reservations GROUP BY status")).all())
    assert rows == {"active": 4, "rejected": 12}


def test_stock_changes_and_reservations_at_the_same_time(pg, valid_listing):
    """The seller edits the stock on two phones while accepting a request:
    nobody's change is lost and the figures always add up."""
    server, engine = pg
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    item = seller.publish(valid_listing, quantity=4)["id"]
    chat = buyer.open_chat(item)
    for _ in range(5):
        before = server.get(f"/listings/{item}").json()
        left = before["available_quantity"]
        r = buyer.ok("POST", f"/conversations/{chat}/reservation", {"quantity": 1})["conversation"]["reservations"][-1]["id"]
        change = lambda by: seller.call("PUT", f"/listings/{item}/stock", json={"available": left + by, "expected": left})  # noqa: B023, E731
        first, second, accepted = together(
            [lambda: change(1), lambda: change(2), lambda: seller.post(f"/reservations/{r}/accept")]
        )
        assert accepted.status_code == 200, accepted.text
        won = [by for by, a in ((1, first), (2, second)) if a.status_code == 200]
        # None wins when the reservation was first. Both may be right when it
        # came between them: the second then said what was true already, or
        # changed the very figure it saw.
        assert all(a.status_code == 200 or a.json()["code"] == "stock_changed" for a in (first, second))
        view = server.get(f"/listings/{item}").json()
        assert view["quantity"] - before["quantity"] in {sum(won), max(won, default=0)}
        assert (view["available_quantity"], view["reserved_quantity"]) == (view["quantity"] - 1, 1)
        history = seller.ok("GET", f"/listings/{item}/stock")["history"]
        assert view["quantity"] == sum(m["units"] for m in history if m["kind"] in ("published", "adjusted"))
        buyer.ok("POST", f"/reservations/{r}/cancel")


def test_the_last_units_change_hands_at_the_same_time(pg, valid_listing):
    server, _ = pg
    seller = Person(server, "Amel")
    item = seller.publish(valid_listing, quantity=3)["id"]
    typed = []
    for n in range(3):
        buyer = Person(server, f"Buyer{n}")
        r = buyer.reserve(buyer.open_chat(item))["id"]
        code = seller.ok("POST", f"/reservations/{r}/handover-code")["code"]
        typed.append(lambda b=buyer, r=r, c=code: b.post(f"/reservations/{r}/handover-confirm", {"code": c}))
    assert codes(together(typed)) == [(200, None)] * 3
    view = server.get(f"/listings/{item}").json()
    assert (view["available_quantity"], view["sold_quantity"], view["status"]) == (0, 3, "sold")


# ---- Sizes and colors ----
def test_the_last_one_of_a_size_goes_to_one_buyer(pg, valid_listing):
    """Six buyers want the only M while two more want an L: only the M's are
    in each other's way."""
    server, engine = pg
    seller = Person(server, "Amel")
    item = seller.publish(valid_listing, variants=[variant("M", "Black", 1), variant("L", "Black", 2)])
    m, large = (v["id"] for v in item["variants"])
    wanted = [m] * 6 + [large] * 2
    buyers = [Person(server, f"Buyer{n}") for n in range(8)]
    chats = [b.open_chat(item["id"]) for b in buyers]
    asked = together(
        [
            lambda b=b, c=c, v=v: b.post(f"/conversations/{c}/reservation", {"variant_id": v})
            for b, c, v in zip(buyers, chats, wanted)
        ]
    )
    assert codes(asked) == [(201, None)] * 8
    ids = [a.json()["conversation"]["reservations"][0]["id"] for a in asked]
    answers = together([lambda r=r: seller.post(f"/reservations/{r}/accept") for r in ids])
    assert sum(a.status_code == 200 for a in answers[:6]) == 1 and [a.status_code for a in answers[6:]] == [200, 200]
    view = server.get(f"/listings/{item['id']}").json()
    assert [(v["available_quantity"], v["reserved_quantity"]) for v in view["variants"]] == [(0, 1), (0, 2)]
    assert view["status"] == "reserved"


def test_the_same_draft_and_the_same_activity_at_once(pg, valid_listing):
    server, engine = pg
    seller, me = Person(server, "Amel"), Person(server, "Bilal")
    item = seller.publish(valid_listing)["id"]
    draft = {"edited_at": "2026-12-20T12:00:00Z", "content": {"category_id": "clothing"}}
    seen = {"listings": [{"listing_id": item, "opened": 1, "seconds": 10}]}
    answers = together(
        [lambda: me.call("PUT", "/me/drafts/draft_1", json=draft)] * 4
        + [lambda: me.post("/me/activity", seen)] * 4
        + [lambda: me.get("/me/recommendations?refresh=true")] * 3
    )
    assert all(a.is_success for a in answers), [a.text for a in answers if not a.is_success]
    assert len(me.ok("GET", "/me/drafts")) == 1
    with engine.connect() as conn:
        assert conn.execute(text("SELECT views, seconds FROM listing_interests")).one() == (4, 40)


def test_the_database_keeps_the_moderation_history(pg):
    server, engine = pg
    amel = Person(server, "Amel")
    with engine.begin() as conn:
        conn.execute(
            text("INSERT INTO moderation_actions (moderator_id, action, note, created_at) VALUES (:id, 'review', '', now())"),
            {"id": amel.id},
        )
    for change in ("UPDATE moderation_actions SET note = 'x'", "DELETE FROM moderation_actions"):
        with pytest.raises(Exception, match="cannot be changed"), engine.begin() as conn:
            conn.execute(text(change))
