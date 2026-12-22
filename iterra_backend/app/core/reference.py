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


class ItemCondition(str, Enum):
    NEW_WITH_TAGS = "new_with_tags"
    LIKE_NEW = "like_new"
    VERY_GOOD = "very_good"
    GOOD = "good"
    FAIR = "fair"


class ListingStatus(str, Enum):
    ACTIVE = "active"
    RESERVED = "reserved"
    SOLD = "sold"
    # Taken down by its owner. Never listed; kept for the deals that mention it.
    REMOVED = "removed"


# Same limit as SellFormConfig.maxPhotos in the app.
MAX_PHOTOS = 8
