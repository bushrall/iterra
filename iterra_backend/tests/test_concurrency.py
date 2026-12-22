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


def test_ten_buyers_reserve_the_same_item(pg, valid_listing):
    server, engine = pg
    seller = Person(server, "Amel")
    item = seller.publish(valid_listing)
    buyers = [Person(server, f"Buyer{n}") for n in range(10)]
    chats = [b.open_chat(item["id"]) for b in buyers]
    answers = together([lambda b=b, c=c: b.post(f"/conversations/{c}/reservation") for b, c in zip(buyers, chats)])
    assert codes(answers) == [(201, None)] + [(409, "listing_reserved")] * 9
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM reservations")).scalar_one() == 1
    assert seller.notifications().count("reservation_created") == 1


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
    reservation = buyer.ok("POST", f"/conversations/{chat}/reservation")["conversation"]["reservations"][0]["id"]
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
    reservation = buyer.ok("POST", f"/conversations/{chat}/reservation")["conversation"]["reservations"][0]["id"]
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
