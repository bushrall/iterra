"""What a person seems to like, worked out from what they did.

Every action is a signal with a weight: buying says more than saving, saving
more than looking, and being shown something says nothing. A signal fades with
time but never quite disappears, so a new interest takes over from an old one
without erasing it.
"""

import math
from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass, field
from datetime import datetime

from app.core.clock import as_utc
from app.models.taste import SearchRecord
from app.services.listing_features import Features, words

BOUGHT, RESERVED, SAVED, MORE = 8.0, 5.0, 4.0, 4.0
LESS, NOT_INTERESTED = -3.0, -5.0
SEARCHED = 1.5
# Chosen at the start; the same as having looked at a few items.
CHOSEN = 3.0
MOST_FOR_VIEWS = 3.0

HALF_LIFE_DAYS = 30
NEVER_BELOW = 0.15
# How much it takes for a liking to be half certain.
HALF_CERTAIN = 4.0


@dataclass(frozen=True)
class Signal:
    listing_id: int
    # Which action, in the words of the `Reason` of the API.
    origin: str
    weight: float


@dataclass
class Preferences:
    """Likings go from -1 (avoid) to 1."""

    categories: dict[str, float] = field(default_factory=dict)
    sections: dict[str, float] = field(default_factory=dict)
    items: dict[str, float] = field(default_factory=dict)
    brands: dict[str, float] = field(default_factory=dict)
    colors: dict[str, float] = field(default_factory=dict)
    wilayas: dict[str, float] = field(default_factory=dict)
    # Keyed by "category|size": a 42 in shoes is not a 42 in trousers.
    sizes: dict[str, float] = field(default_factory=dict)
    # Usual price by category: [logarithm of the price, how sure].
    prices: dict[str, list[float]] = field(default_factory=dict)
    # Usual condition: [index, how sure]. None: unknown.
    condition: list[float] | None = None
    # Words searched for, by weight.
    searches: list[list] = field(default_factory=list)
    # The categories this person chose, and what they actually did with them.
    chosen: list[str] = field(default_factory=list)
    # What to look for similar items to, strongest first: [listing, origin, weight].
    anchors: list[list] = field(default_factory=list)
    disliked: list[int] = field(default_factory=list)
    # 0: nothing is known. Towards 1: the actions speak for themselves.
    confidence: float = 0.0


def faded(weight: float, when: datetime, now: datetime) -> float:
    days = max(0.0, (now - as_utc(when)).total_seconds() / 86400)
    return weight * max(NEVER_BELOW, 0.5 ** (days / HALF_LIFE_DAYS))


def view_weight(views: int, seconds: int) -> float:
    """A glance is not an interest: it takes a few seconds, or coming back."""
    if views < 2 and seconds < 5:
        return 0.0
    return min(MOST_FOR_VIEWS, 0.5 * views + min(seconds, 180) / 60)


def certain(weight: float) -> float:
    return weight / (abs(weight) + HALF_CERTAIN)


def build(
    signals: Iterable[Signal],
    known: dict[int, Features],
    searches: Iterable[SearchRecord],
    interests: dict | None,
    wilaya: str | None,
    now: datetime,
) -> Preferences:
    sums: dict[str, defaultdict[str, float]] = {
        name: defaultdict(float) for name in ("categories", "sections", "items", "brands", "colors", "wilayas", "sizes")
    }
    prices: defaultdict[str, list[float]] = defaultdict(lambda: [0.0, 0.0])
    condition = [0.0, 0.0]
    evidence = 0.0
    by_listing: dict[int, Signal] = {}

    signals = [s for s in signals if s.listing_id in known]
    for s in signals:
        f, w = known[s.listing_id], s.weight
        # "Less like this" is about this kind of item, not a whole category.
        sums["categories"][f.category] += w if w > 0 else w * 0.2
        if f.section:
            sums["sections"][f.section] += w
        if f.item:
            sums["items"][f.item] += w
        if f.brand:
            sums["brands"][f.brand] += w
        if w > 0:
            evidence += w
            for color in f.colors:
                sums["colors"][color] += w / len(f.colors)
            for size in f.sizes:
                sums["sizes"][f"{f.category}|{size}"] += w / len(f.sizes)
            sums["wilayas"][f.wilaya] += w
            prices[f.category][0] += w * math.log(max(1, f.price))
            prices[f.category][1] += w
            condition[0] += w * f.condition
            condition[1] += w
        best = by_listing.get(s.listing_id)
        if best is None or abs(w) > abs(best.weight):
            by_listing[s.listing_id] = s

    looked_for = []
    for search in searches:
        w = faded(SEARCHED, search.created_at, now)
        evidence += w
        if search.category_id:
            sums["categories"][search.category_id] += w
            if search.min_price or search.max_price:
                low, high = search.min_price or 0, search.max_price or (search.min_price or 0) * 2
                prices[search.category_id][0] += w * math.log(max(1, (low + high) / 2))
                prices[search.category_id][1] += w
        if search.section:
            sums["sections"][search.section] += w
        for w_id in search.wilaya_ids[:5]:
            sums["wilayas"][w_id] += w / min(5, len(search.wilaya_ids))
        if asked := sorted(words(search.text)):
            looked_for.append([asked, round(w, 3)])

    chosen = list((interests or {}).get("categories") or [])
    for category in chosen:
        sums["categories"][category] += CHOSEN
    if wilaya:
        sums["wilayas"][wilaya] += CHOSEN

    liked = sorted((s for s in by_listing.values() if s.weight >= 1.0), key=lambda s: (-s.weight, -s.listing_id))
    return Preferences(
        **{name: {k: round(certain(w), 3) for k, w in values.items() if w} for name, values in sums.items()},
        prices={c: [round(total / w, 3), round(certain(w), 3)] for c, (total, w) in prices.items() if w > 0},
        condition=[round(condition[0] / condition[1], 2), round(certain(condition[1]), 3)] if condition[1] else None,
        searches=looked_for[:10],
        chosen=chosen,
        anchors=[[s.listing_id, s.origin, round(s.weight, 3)] for s in liked[:15]],
        disliked=[s.listing_id for s in by_listing.values() if s.weight < 0][:50],
        confidence=round(evidence / (evidence + 6), 3),
    )
