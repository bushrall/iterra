"""Picked for you: what is recorded, what is recommended and what never is."""

from datetime import timedelta

import pytest
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.config import Settings
from app.database import create_db_engine
from app.models.user import UserRecord
from app.services import community_links, recommendation_service
from app.services.community_links import CommunityLinks
from app.services.recommendation_service import RecommendationService
from tests.conftest import make_client
from tests.people import Person, refused
from tests.shared import things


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
def sellers(server):
    return [Person(server, f"Seller{n}") for n in range(4)]


@pytest.fixture
def me(server):
    return Person(server, "Bilal")


SECTIONS = {
    "clothing": ("Tops", "Shirt"), "shoes": ("Sneakers", "Sneakers"), "tech": ("Laptops", "Laptop"),
    "home": ("Lamps", "Lamp"), "leisure": ("Books", "Novel"),
}  # fmt: skip


@pytest.fixture
def shop(sellers, valid_listing):
    """Four items of each kind, from different sellers. Returns ids by category."""
    made = {category: [] for category in SECTIONS}
    for n in range(4):
        for category, (section, item) in SECTIONS.items():
            made[category].append(
                sellers[n].publish(
                    valid_listing, title=f"{item} number {n}", category_id=category, price=2000 + 100 * n, description="",
                    attributes=things(section, item=item),
                )["id"]
            )  # fmt: skip
    return made


def feed(person, query="?refresh=true&limit=50"):
    return person.ok("GET", f"/me/recommendations{query}")


def ids(page):
    return [i["listing"]["id"] for i in page["items"]]


def share(page, wanted, among=6):
    return sum(i in wanted for i in ids(page)[:among])


def look_at(person, listing_id, seconds=60, opened=2):
    person.ok("POST", "/me/activity", {"listings": [{"listing_id": listing_id, "opened": opened, "seconds": seconds}]})


def favourite(person, listing_id):
    person.ok("PUT", f"/me/favourites/{listing_id}")


# ---- Somebody new ----
def test_somebody_new_gets_a_varied_feed(me, shop):
    page = feed(me)
    assert not page["personal"] and len(page["items"]) == 20
    assert len({i["listing"]["category_id"] for i in page["items"][:6]}) >= 4
    assert {i["reason"] for i in page["items"]} <= {"new", "popular", "wilaya"}


def test_what_was_chosen_at_the_start_counts_at_once(me, shop):
    me.ok("PATCH", "/me", {"interests": {"categories": ["leisure"], "max_price": 5000}})
    assert me.ok("GET", "/me")["interests"]["categories"] == ["leisure"]
    page = feed(me, "?limit=50")
    assert share(page, shop["leisure"], among=5) >= 2 and page["items"][0]["reason"] == "interests"
    assert me.call("PATCH", "/me", json={"interests": {"categories": ["houses"]}}).status_code == 422


def test_an_empty_marketplace_is_an_empty_feed(me):
    assert feed(me) == {"items": [], "next_cursor": None, "personal": False}


# ---- Learning ----
def test_looking_changes_the_feed(me, shop):
    before = share(feed(me), shop["tech"])
    for i in shop["tech"][:2]:
        look_at(me, i, seconds=120)
    page = feed(me)
    assert share(page, shop["tech"], among=4) >= 2 > 0 and share(page, shop["tech"]) > before
    assert page["personal"]


def test_a_glance_or_being_shown_is_not_an_interest(me, shop, engine):
    me.ok("POST", "/me/activity", {"listings": [{"listing_id": shop["tech"][0], "shown": 5, "opened": 1, "seconds": 2}]})
    with Session(engine) as db:
        signals, _ = RecommendationService(db).signals(me.id, utcnow())
    assert signals == []


def test_stronger_actions_count_more(me, sellers, shop, engine):
    look_at(me, shop["home"][0], seconds=20)
    favourite(me, shop["leisure"][0])
    chat = me.open_chat(shop["tech"][1])
    me.ask_for(chat)
    with Session(engine) as db:
        likes, _ = RecommendationService(db).calculate(db.get(UserRecord, me.id))
    assert likes.categories["tech"] > likes.categories["leisure"] > likes.categories["home"] > 0


def test_a_new_interest_takes_over_from_an_old_one(me, shop, engine):
    for i in shop["leisure"][:3]:
        favourite(me, i)
    with engine.begin() as conn:
        conn.execute(text("UPDATE favourites SET created_at = :t"), {"t": utcnow() - timedelta(days=120)})
    favourite(me, shop["shoes"][0])
    favourite(me, shop["shoes"][1])
    with Session(engine) as db:
        likes, _ = RecommendationService(db).calculate(db.get(UserRecord, me.id))
    assert likes.categories["shoes"] > likes.categories["leisure"] > 0  # fades, never forgotten


def test_searching_counts(me, shop):
    me.ok("POST", "/me/activity", {"searches": [{"text": "sneakers"}, {"text": "sneakers", "category_id": "shoes"}]})
    page = feed(me)
    assert share(page, shop["shoes"], among=3) >= 2
    assert "searched" in {i["reason"] for i in page["items"][:3]}


def test_the_reason_is_true(me, shop):
    favourite(me, shop["tech"][0])
    top = next(i for i in feed(me)["items"] if i["listing"]["id"] in shop["tech"][1:])
    assert top["reason"] == "saved"


def test_saving_renews_the_feed_without_asking(me, shop):
    first = feed(me, "?limit=5")
    assert ids(feed(me, "?limit=5")) == ids(first)
    favourite(me, shop["tech"][0])
    favourite(me, shop["tech"][1])
    assert ids(feed(me, "?limit=5")) != ids(first)


# ---- What is never recommended ----
def test_what_is_left_out(server, me, sellers, shop, valid_listing):
    mine = me.publish(valid_listing, title="My own")["id"]
    removed, sold, blocked = shop["tech"][0], shop["tech"][1], shop["tech"][2]
    sellers[0].ok("DELETE", f"/listings/{removed}")
    sellers[1].ok("PUT", f"/listings/{sold}/stock", {"available": 0, "expected": 1})
    me.ok("PUT", f"/me/blocks/{sellers[2].id}")
    shown = ids(feed(me))
    assert not {mine, removed, sold, blocked} & set(shown) and shop["tech"][3] in shown


def test_an_item_that_disappears_leaves_the_pages_already_made(me, sellers, shop):
    first = feed(me, "?limit=5")
    rest = ids(feed(me, "?limit=50"))[5:]
    seller_of = {i: sellers[n] for items in shop.values() for n, i in enumerate(items)}
    seller_of[rest[0]].ok("DELETE", f"/listings/{rest[0]}")
    assert ids(feed(me, f"?limit=50&cursor={first['next_cursor']}")) == rest[1:]


def test_feedback(me, shop):
    top = ids(feed(me))[0]
    me.ok("PUT", f"/me/recommendations/feedback/{top}", {"kind": "not_interested"})
    assert top not in ids(feed(me, "?limit=50"))
    me.ok("DELETE", f"/me/recommendations/feedback/{top}")
    assert top in ids(feed(me))
    me.ok("PUT", f"/me/recommendations/feedback/{shop['home'][0]}", {"kind": "more"})
    page = feed(me)
    assert share(page, shop["home"], among=5) >= 2
    before = [ids(page).index(i) for i in shop["home"][1:]]
    me.ok("PUT", f"/me/recommendations/feedback/{shop['home'][0]}", {"kind": "less"})
    after = ids(feed(me))
    assert shop["home"][0] not in after and sum(after.index(i) for i in shop["home"][1:]) > sum(before)
    assert me.call("PUT", f"/me/recommendations/feedback/{top}", json={"kind": "hate"}).status_code == 422


# ---- Variety ----
def test_no_seller_and_no_kind_fills_the_top(me, sellers, valid_listing, shop):
    for n in range(12):
        sellers[0].publish(valid_listing, title=f"Phone {n}", category_id="phones", attributes=things("Phones", item="Phone"))
    favourite(me, shop["tech"][3])
    top = feed(me)["items"][:10]
    counts = {}
    for i in top:
        counts[i["listing"]["seller_id"]] = counts.get(i["listing"]["seller_id"], 0) + 1
    assert max(counts.values()) <= 4
    assert len({i["listing"]["category_id"] for i in top}) >= 3


def test_the_same_item_twice_appears_once(me, sellers, valid_listing):
    for title in ("Oak table", "oak  table"):
        sellers[0].publish(valid_listing, title=title)
    assert len(feed(me)["items"]) == 1


# ---- Pages ----
def test_pages(me, shop):
    seen, cursor = [], None
    for _ in range(10):
        page = feed(me, "?limit=6" + (f"&cursor={cursor}" if cursor else ""))
        seen += ids(page)
        cursor = page["next_cursor"]
        if cursor is None:
            break
    assert len(seen) == len(set(seen)) == 20
    old = feed(me, "?limit=6")["next_cursor"]
    feed(me)
    refused(me.get(f"/me/recommendations?cursor={old}"), 409, "feed_changed")
    assert me.get("/me/recommendations?cursor=x").status_code == 422


# ---- People with the same likings ----
def test_what_people_like_together(server, sellers, shop, engine, monkeypatch):
    monkeypatch.setattr(
        community_links, "get_settings", lambda: Settings(_env_file=None, recommendation_min_community=4, recommendation_min_people=3)
    )
    lamp, novel = shop["home"][0], shop["leisure"][0]
    people = [Person(server, f"Reader{n}") for n in range(4)]
    for n, person in enumerate(people):
        favourite(person, lamp)
        favourite(person, novel)
        favourite(person, shop["shoes"][n])  # one each: a coincidence
    with Session(engine) as db:
        assert CommunityLinks(db).renew() > 0
        rows = set(db.execute(text("SELECT source, target FROM recommendation_links WHERE kind = 'item'")).all())
    assert rows == {(str(lamp), str(novel)), (str(novel), str(lamp))}
    me = Person(server, "Zed")
    favourite(me, lamp)
    reasons = {i["listing"]["id"]: i["reason"] for i in feed(me)["items"]}
    assert reasons[novel] == "similar_people"
    assert "Reader" not in str(feed(me))


def test_a_small_community_teaches_nothing(server, sellers, shop, engine):
    for n in range(3):
        person = Person(server, f"Reader{n}")
        favourite(person, shop["home"][0])
        favourite(person, shop["leisure"][0])
    with Session(engine) as db:
        assert CommunityLinks(db).renew() == 0


# ---- Settings and privacy ----
def test_the_weights_are_a_setting(monkeypatch, me, shop, sellers, valid_listing):
    near = sellers[0].publish(valid_listing, title="Around the corner", wilaya_id="tamanrasset")["id"]
    me.ok("PATCH", "/me", {"wilaya_id": "tamanrasset"})
    monkeypatch.setattr(
        recommendation_service, "get_settings", lambda: Settings(_env_file=None, recommendation_weights={"near": 50})
    )
    assert ids(feed(me))[0] == near


def test_forgetting(me, shop, engine):
    look_at(me, shop["tech"][0])
    me.ok("POST", "/me/activity", {"searches": [{"text": "lamp"}]})
    me.ok("PUT", f"/me/recommendations/feedback/{shop['home'][0]}", {"kind": "more"})
    feed(me)
    assert me.call("DELETE", "/me/recommendations/history").status_code == 204
    with engine.connect() as conn:
        for table in ("listing_interests", "searches", "recommendation_feedback", "recommendation_profiles"):
            assert conn.execute(text(f"SELECT count(*) FROM {table}")).scalar_one() == 0
    assert not feed(me)["personal"]


def test_only_the_latest_searches_are_kept(me, engine):
    for _ in range(3):
        me.ok("POST", "/me/activity", {"searches": [{"text": f"word{n}"} for n in range(20)]})
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM searches")).scalar_one() == 40


def test_unknown_and_own_items_are_ignored(me, valid_listing, engine):
    mine = me.publish(valid_listing)["id"]
    me.ok("POST", "/me/activity", {"listings": [{"listing_id": mine, "opened": 3}, {"listing_id": 999, "opened": 1}]})
    with engine.connect() as conn:
        assert conn.execute(text("SELECT count(*) FROM listing_interests")).scalar_one() == 0


def test_other_people_do_not_influence_my_history(me, sellers, shop, engine):
    look_at(sellers[0], shop["tech"][1])
    with Session(engine) as db:
        assert RecommendationService(db).signals(me.id, utcnow()) == ([], {})


def test_the_evaluation_script(server, sellers, engine, valid_listing):
    """On a made-up community with clear likings, the recommendations find what
    was hidden from them more often than "newest first"."""
    from scripts.evaluate_recommendations import evaluate

    made = {category: [] for category in SECTIONS}
    for n in range(8):
        for category, (section, item) in SECTIONS.items():
            made[category].append(
                sellers[n % 4].publish(
                    valid_listing, title=f"{item} {n}", category_id=category, attributes=things(section, item=item)
                )["id"]
            )  # fmt: skip
    for n, category in enumerate(SECTIONS):
        person = Person(server, f"Fan{n}")
        for i in reversed(made[category]):  # the oldest ones last: "newest first" does not show them
            favourite(person, i)
    with Session(engine) as db:
        found = evaluate(db, top=10, people=50)
        assert found["people"] == 5 and found["hidden"] == 10
        assert found["recommended"] >= 0.6 > found["newest"]
        assert evaluate(db, top=10, people=50) == found  # reads only


def test_a_large_marketplace_stays_quick(engine, me, sellers, db_path):
    """5,000 listings: a new feed and a page of similar items in good time."""
    import json
    import time

    kinds = list(SECTIONS.items())
    now = utcnow()
    rows = []
    for n in range(5000):
        category, (section, item) = kinds[n % len(kinds)]
        rows.append(
            {
                "title": f"{item} {n}", "category_id": category, "section": section, "owner": sellers[n % 4].id,
                "price": 1000 + n, "attributes": json.dumps(things(section, item=item)), "at": now - timedelta(minutes=n),
            }
        )  # fmt: skip
    with engine.begin() as conn:
        conn.execute(
            text(
                "INSERT INTO listings (title, description, price, category_id, condition, wilaya_id, seller_id, owner_id,"
                " open_to_offers, status, photo_count, image_refs, attributes, created_at, section, initial_quantity, quantity)"
                " VALUES (:title, '', :price, :category_id, 'good', 'oran', 'x', :owner, 1, 'active', 1, '[]', :attributes,"
                " :at, :section, 1, 1)"
            ),
            rows,
        )
    favourite(me, 7)
    look_at(me, 9)
    start = time.perf_counter()
    first = feed(me, "?limit=20")
    calculated = time.perf_counter() - start
    start = time.perf_counter()
    feed(me, f"?limit=20&cursor={first['next_cursor']}")
    stored = time.perf_counter() - start
    start = time.perf_counter()
    assert me.ok("GET", "/listings/7/similar")["total"] > 100
    similar = time.perf_counter() - start
    print(f"calculated {calculated:.2f} s, stored {stored:.2f} s, similar {similar:.2f} s")
    assert calculated < 5 and stored < 1 and similar < 3
