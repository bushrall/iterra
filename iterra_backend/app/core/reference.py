"""Reference values shared with the Flutter app.

These mirror lib/data/reference/ (category and wilaya ids) and
the ItemCondition enum of the app. Keep both sides in sync when one changes.
"""

from enum import Enum

CATEGORY_IDS: frozenset[str] = frozenset(
    {"clothing", "shoes", "acc", "phones", "tech", "home", "leisure", "vehicles", "other"}
)

# The 58 wilayas, in official order (01 Adrar to 58 El Meniaa).
WILAYA_IDS: frozenset[str] = frozenset(
    {
        "adrar", "chlef", "laghouat", "oeb", "batna", "bejaia", "biskra", "bechar", "blida", "bouira",
        "tamanrasset", "tebessa", "tlemcen", "tiaret", "tizi", "alger", "djelfa", "jijel", "setif", "saida",
        "skikda", "sba", "annaba", "guelma", "const", "medea", "mosta", "msila", "mascara", "ouargla", "oran",
        "bayadh", "illizi", "bba", "boum", "tarf", "tindouf", "tissemsilt", "oued", "khenchela", "ahras",
        "tipaza", "mila", "defla", "naama", "temouchent", "ghardaia", "relizane", "timimoun", "bbm",
        "djellal", "abbes", "insalah", "inguezzam", "touggourt", "djanet", "mghair", "meniaa",
    }
)

# Latitude and longitude of the chief town of each wilaya, roughly: only used
# to tell whether two wilayas are near each other.
WILAYA_POSITIONS: dict[str, tuple[float, float]] = {
    "adrar": (27.9, -0.3), "chlef": (36.2, 1.3), "laghouat": (33.8, 2.9), "oeb": (35.9, 7.1), "batna": (35.6, 6.2),
    "bejaia": (36.8, 5.1), "biskra": (34.9, 5.7), "bechar": (31.6, -2.2), "blida": (36.5, 2.8), "bouira": (36.4, 3.9),
    "tamanrasset": (22.8, 5.5), "tebessa": (35.4, 8.1), "tlemcen": (34.9, -1.3), "tiaret": (35.4, 1.3),
    "tizi": (36.7, 4.0), "alger": (36.8, 3.1), "djelfa": (34.7, 3.3), "jijel": (36.8, 5.8), "setif": (36.2, 5.4),
    "saida": (34.8, 0.2), "skikda": (36.9, 6.9), "sba": (35.2, -0.6), "annaba": (36.9, 7.8), "guelma": (36.5, 7.4),
    "const": (36.4, 6.6), "medea": (36.3, 2.8), "mosta": (35.9, 0.1), "msila": (35.7, 4.5), "mascara": (35.4, 0.1),
    "ouargla": (31.9, 5.3), "oran": (35.7, -0.6), "bayadh": (33.7, 1.0), "illizi": (26.5, 8.5), "bba": (36.1, 4.8),
    "boum": (36.8, 3.5), "tarf": (36.8, 8.3), "tindouf": (27.7, -8.1), "tissemsilt": (35.6, 1.8), "oued": (33.4, 6.9),
    "khenchela": (35.4, 7.1), "ahras": (36.3, 8.0), "tipaza": (36.6, 2.4), "mila": (36.5, 6.3), "defla": (36.3, 2.0),
    "naama": (33.3, -0.3), "temouchent": (35.3, -1.1), "ghardaia": (32.5, 3.7), "relizane": (35.7, 0.6),
    "timimoun": (29.3, 0.2), "bbm": (21.3, 0.9), "djellal": (34.4, 5.1), "abbes": (30.1, -2.2), "insalah": (27.2, 2.5),
    "inguezzam": (19.6, 5.8), "touggourt": (33.1, 6.1), "djanet": (24.6, 9.5), "mghair": (34.0, 5.9),
    "meniaa": (30.6, 2.9),
}  # fmt: skip


class ItemCondition(str, Enum):
    NEW_WITH_TAGS = "new_with_tags"
    LIKE_NEW = "like_new"
    VERY_GOOD = "very_good"
    GOOD = "good"
    FAIR = "fair"


class ListingStatus(str, Enum):
    # Units are left.
    ACTIVE = "active"
    # Nothing is left for now, but some units are only held and may come back.
    RESERVED = "reserved"
    # Sold out. New stock makes it active again.
    SOLD = "sold"
    # Taken down by its owner. Never listed; kept for the deals that mention it.
    REMOVED = "removed"


# Same limit as SellFormConfig.maxPhotos in the app.
MAX_PHOTOS = 8

# Most identical units one listing can offer at a time.
MAX_UNITS = 999

# Most combinations of size and color of one listing.
MAX_VARIANTS = 60

# Most a reservation can amount to (fits the 32-bit price columns).
MAX_TOTAL = 2_000_000_000
