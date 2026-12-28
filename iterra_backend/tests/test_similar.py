"""Similar items: comparable ones, the closest first."""

import pytest

from app.core.config import Settings
from app.services import similar_service
from tests.conftest import make_client
from tests.people import Person
from tests.shared import things, variant


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        yield c


@pytest.fixture
def amel(server):
    return Person(server, "Amel")


@pytest.fixture
def bilal(server):
    return Person(server, "Bilal")


@pytest.fixture
def make(amel, valid_listing):
    def publish(title, section="Tops", by=amel, **more):
        details = {k: more.pop(k) for k in ("item", "brand", "size", "color") if k in more}
        base = {**valid_listing, "price": 2000, "condition": "very_good", "description": "", "attributes": things(section, **details)}
        return by.publish(base, title=title, **more)["id"]

    return publish


def similar(person, listing_id, query=""):
    page = person.ok("GET", f"/listings/{listing_id}/similar{query}")
    return page, {i["listing"]["id"]: i["tier"] for i in page["items"]}


def test_the_closest_come_first(make, bilal):
    shirt = make("Black Zara shirt", item="Shirt", brand="Zara", size="M", color="Black")
    twin = make("Zara shirt, black", item="Shirt", brand="Zara", size="M", color="Black")
    grey = make("Grey shirt", item="Shirt", brand="Mango", size="M", color="Grey")
    worn = make("Shirt with a hole", item="Shirt", size="M", color="Black", condition="fair")
    other_size = make("Black Zara shirt large", item="Shirt", brand="Zara", size="XL", color="Black")
    trousers = make("Jeans", "Trousers", item="Jeans", size="M")
    phone = make("Galaxy", "Phones", category_id="phones", price=2000)
    page, tiers = similar(bilal, shirt)
    order = list(tiers)
    assert order[0] == twin and order.index(grey) < order.index(worn)
    assert tiers[twin] == tiers[grey] == "very_close" and tiers[worn] == "strong"
    # Another size is never called close, however alike.
    assert tiers[other_size] == "related" and order.index(worn) < order.index(other_size)
    assert tiers[trousers] in ("related", "broader")
    assert phone not in tiers and shirt not in tiers
    assert page["total"] == 5 and page["has_size"]
    ranks = [("very_close", "strong", "related", "broader").index(t) for t in tiers.values()]
    assert ranks == sorted(ranks)


def test_only_the_same_size(make, bilal):
    shirt = make("Shirt one", size="M")
    same = make("Shirt two", size="M")
    make("Shirt three", size="L")
    make("Shirt four")  # size unknown: not claimed to be the same
    assert list(similar(bilal, shirt, "?same_size=true")[1]) == [same]


def test_a_combination_in_stock_counts_as_its_size(server, make, amel, bilal):
    shirt = make("Shirt one", size="L")
    many = make("Shirt two", variants=[variant("M", quantity=1), variant("L", quantity=1)])
    assert similar(bilal, shirt)[1][many] == "very_close"
    listing = server.get(f"/listings/{many}").json()
    amel.ok("PUT", f"/listings/{many}/stock", {"available": 0, "expected": 1, "variant_id": listing["variants"][1]["id"]})
    assert similar(bilal, shirt)[1][many] == "related"  # no L left


def test_missing_details_still_give_something(make, bilal, valid_listing, amel):
    old = amel.publish(valid_listing, title="Wool coat", attributes=[], description="")["id"]
    other = amel.publish(valid_listing, title="Long wool coat", attributes=[], description="")["id"]
    assert similar(bilal, old)[1][other] in ("very_close", "strong")


def test_what_cannot_be_bought_or_seen_is_left_out(server, make, amel, bilal):
    chahra = Person(server, "Chahra")
    shirt = make("Shirt one", size="M")
    removed, sold = make("Shirt two", size="M"), make("Shirt three", size="M")
    blocked = make("Shirt four", size="M", by=chahra)
    amel.ok("DELETE", f"/listings/{removed}")
    amel.ok("PUT", f"/listings/{sold}/stock", {"available": 0, "expected": 1})
    assert list(similar(bilal, shirt)[1]) == [blocked]
    bilal.ok("PUT", f"/me/blocks/{chahra.id}")
    assert similar(bilal, shirt)[1] == {}
    assert server.get(f"/listings/{removed}/similar").status_code == 404


def test_pages_do_not_overlap(make, bilal):
    shirt = make("Shirt")
    others = {make(f"Shirt number {n}") for n in range(7)}
    seen = []
    for offset in (0, 3, 6):
        seen += similar(bilal, shirt, f"?limit=3&offset={offset}")[1]
    assert len(seen) == 7 and set(seen) == others


def test_the_weights_are_a_setting(monkeypatch, make, bilal):
    shirt = make("Shirt", brand="Zara", color="Black")
    make("Same brand", brand="Zara", color="White")
    score = similar(bilal, shirt)[0]["items"][0]["score"]
    monkeypatch.setattr(similar_service, "get_settings", lambda: Settings(_env_file=None, similarity_weights={"brand": 9}))
    assert similar(bilal, shirt)[0]["items"][0]["score"] > score
