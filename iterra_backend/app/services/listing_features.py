"""What a listing is about, read from what its seller wrote.

The app stores the details of an item as labelled lines (`attributes`). Their
English labels never change, so they can be read here without the app's
catalogue. A detail that is missing stays empty: nothing is guessed.
"""

import math
import re
import unicodedata
from collections.abc import Iterable
from dataclasses import dataclass

from app.core.reference import WILAYA_POSITIONS, ItemCondition
from app.models.listing import ListingRecord

# The first line of a listing names its section, under one of these labels.
SECTION_LABELS = ("Section", "Type")
_ITEM = ("Item", "What is it?")
_BRAND = ("Brand", "Brand (optional)")
_SIZE = ("Size", "EU size", "Age range")
_NO_BRAND = {"no brand", "handmade", "other"}
# What people type for "any size" says nothing about the size.
_NO_SIZE = {"one size"}

_CONDITIONS = [c.value for c in ItemCondition]  # best first

# Words too common to say what an item is (English, French, Arabic).
_STOP = frozenset(
    "the and for with from very good new like this that are was size color used sold sell price item "
    "une des les pour avec dans sur tres bon etat neuf comme est pas plus par taille couleur prix vends vend "
    "من في على مع هذا هذه جديد جدا حالة سعر".split()
)

_COLOR_FAMILIES = (
    {"black", "grey", "navy"},
    {"white", "beige", "silver"},
    {"beige", "brown", "gold"},
    {"red", "burgundy", "pink"},
    {"orange", "yellow", "gold"},
    {"blue", "navy"},
    {"purple", "pink", "burgundy"},
    {"grey", "silver"},
)


@dataclass(frozen=True)
class Features:
    listing_id: int
    owner_id: int | None
    category: str
    section: str | None
    item: str
    brand: str
    model: str
    sizes: frozenset[str]
    colors: frozenset[str]
    condition: int
    price: int
    wilaya: str
    words: frozenset[str]


def section_of(attributes: list[dict]) -> str | None:
    if attributes and attributes[0].get("label", {}).get("en") in SECTION_LABELS:
        return attributes[0].get("value", {}).get("en") or None
    return None


def key(text: str) -> str:
    return " ".join(text.split()).casefold()


def words(*texts: str) -> frozenset[str]:
    """The telling words, without accents, case or a final plural "s"."""
    plain = unicodedata.normalize("NFKD", " ".join(texts)).casefold()
    plain = "".join(c for c in plain if not unicodedata.combining(c))
    found = (w.rstrip("s") if len(w) > 3 else w for w in re.findall(r"\w+", plain) if len(w) >= 3)
    return frozenset(w for w in found if w not in _STOP)


def features(listing: ListingRecord, choices: Iterable[tuple[str, str]] = ()) -> Features:
    """`choices`: size and color of the variants that are in stock. They
    replace the single size and color of a listing that has none."""
    lines: dict[str, str] = {}
    for line in listing.attributes:
        lines.setdefault(line.get("label", {}).get("en", ""), key(line.get("value", {}).get("en", "")))

    def read(labels: Iterable[str]) -> str:
        return next((lines[label] for label in labels if lines.get(label)), "")

    choices = list(choices)
    sizes = {size for size, _ in choices if size} or {read(_SIZE)}
    colors = {color for _, color in choices if color} or {read(("Color",))}
    brand = read(_BRAND)
    return Features(
        listing_id=listing.id,
        owner_id=listing.owner_id,
        category=listing.category_id,
        section=listing.section,
        item=read(_ITEM),
        brand="" if brand in _NO_BRAND else brand,
        model=read(("Model",)),
        sizes=frozenset(sizes - {""} - _NO_SIZE),
        colors=frozenset(colors - {""}),
        condition=_CONDITIONS.index(listing.condition) if listing.condition in _CONDITIONS else 2,
        price=listing.price,
        wilaya=listing.wilaya_id,
        words=words(listing.title, listing.description[:300]),
    )


def color_likeness(a: Iterable[str], b: Iterable[str]) -> float:
    """1: a color in common. 0.5: related ones, such as red and burgundy."""
    a, b = set(a), set(b)
    if a & b:
        return 1.0
    return 0.5 if any(a & family and b & family for family in _COLOR_FAMILIES) else 0.0


def price_likeness(a: int, b: int) -> float:
    """1: the same price. About 0.5 when one is half as dear again, 0 from
    three times the price."""
    ratio = max(a, b) / max(1, min(a, b))
    return max(0.0, 1 - math.log(ratio) / math.log(3))


def nearness(a: str, b: str) -> float:
    """1: the same wilaya. 0.5 about 150 km away, close to 0 beyond 500 km."""
    if a == b:
        return 1.0
    if a not in WILAYA_POSITIONS or b not in WILAYA_POSITIONS:
        return 0.0
    (lat1, lon1), (lat2, lon2) = WILAYA_POSITIONS[a], WILAYA_POSITIONS[b]
    east = (lon2 - lon1) * math.cos(math.radians((lat1 + lat2) / 2))
    return math.exp(-math.hypot(lat2 - lat1, east) * 111 / 220)


def overlap(a: frozenset[str], b: frozenset[str]) -> float:
    """Share of the shorter text's words found in the other one."""
    return len(a & b) / min(len(a), len(b)) if a and b else 0.0
