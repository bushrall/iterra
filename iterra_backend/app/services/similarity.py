"""How alike two listings are: a score from 0 to 1 and a tier.

Only what both sellers wrote is compared. A detail known for one item alone
counts for little and pulls the score towards the middle; it is never treated
as a match. The size is not a matter of degree: another size is never a close
match, however alike the two items are.
"""

from dataclasses import dataclass

from app.services.listing_features import Features, color_likeness, nearness, overlap, price_likeness

TIERS = ("very_close", "strong", "related", "broader")

DEFAULT_WEIGHTS: dict[str, float] = {
    "category": 1.0,
    "section": 2.5,
    "item": 1.5,
    "size": 1.5,
    "color": 0.8,
    "brand": 1.2,
    "model": 1.0,
    "condition": 0.6,
    "price": 1.2,
    "near": 0.5,
    "words": 1.2,
}

RELATED_CATEGORIES: dict[str, frozenset[str]] = {
    "clothing": frozenset({"shoes", "acc"}),
    "shoes": frozenset({"clothing"}),
    "acc": frozenset({"clothing"}),
    "phones": frozenset({"tech"}),
    "tech": frozenset({"phones"}),
}

# Known for one of the two only.
_UNKNOWN_VALUE = 0.4
_UNKNOWN_SHARE = 0.4


@dataclass(frozen=True)
class Match:
    score: float
    tier: str | None  # None: not worth showing next to each other


def compare(a: Features, b: Features, weights: dict[str, float]) -> Match:
    """`a`: the item somebody looks at. `b`: the one that may be shown."""
    total = reached = 0.0

    def add(name: str, value: float | None, *, known: bool = True) -> None:
        nonlocal total, reached
        if value is None:  # known for neither
            return
        weight = weights[name] * (1 if known else _UNKNOWN_SHARE)
        total += weight
        reached += weight * (value if known else _UNKNOWN_VALUE)

    def same(name: str, x: str | None, y: str | None) -> None:
        if x or y:
            add(name, float(x == y), known=bool(x and y))

    same_category = a.category == b.category
    add("category", 1.0 if same_category else 0.3 if b.category in RELATED_CATEGORIES.get(a.category, ()) else 0.0)
    same("section", a.section, b.section)
    same("item", a.item, b.item)
    same("brand", a.brand, b.brand)
    same("model", a.model, b.model)
    if a.sizes or b.sizes:
        add("size", float(bool(a.sizes & b.sizes)), known=bool(a.sizes and b.sizes))
    colors = color_likeness(a.colors, b.colors)
    if a.colors or b.colors:
        add("color", colors, known=bool(a.colors and b.colors))
    steps = abs(a.condition - b.condition)
    price = price_likeness(a.price, b.price)
    common = overlap(a.words, b.words)
    add("condition", 1 - steps / 4)
    add("price", price)
    add("near", nearness(a.wilaya, b.wilaya))
    add("words", common)
    score = reached / total if total else 0.0

    # The same kind of thing: same section and, when both say it, same item.
    if a.section and b.section:
        same_kind = a.section == b.section and not (a.item and b.item and a.item != b.item)
    else:
        same_kind = bool(a.item and a.item == b.item) or common >= 0.5
    same_size = not a.sizes or bool(a.sizes & b.sizes)
    if same_category and same_kind and same_size:
        close_color = not a.colors or not b.colors or colors > 0
        if close_color and steps <= 1 and price >= 0.6:
            return Match(score, "very_close")
        if steps <= 2 and price >= 0.25:
            return Match(score, "strong")
    if same_category and price >= 0.2 and (same_kind or a.section == b.section or common > 0 or a.brand and a.brand == b.brand):
        return Match(score, "related")
    if same_category:
        return Match(score, "broader")
    if b.category in RELATED_CATEGORIES.get(a.category, ()) and price > 0 and (common > 0 or (a.brand and a.brand == b.brand)):
        return Match(score, "broader")
    return Match(score, None)
