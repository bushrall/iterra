"""Do the recommendations find what people really liked?

For everybody who saved or reserved enough items, their latest ones are hidden
from the calculation, and we look at how many of them come back among the first
results. The same is measured for "newest first": the recommendations are worth
something only if they do better.

Reads the database of ITERRA_DATABASE_URL and changes nothing. Prints no name
and no account, only totals.

    python -m scripts.evaluate_recommendations [--top 20] [--people 200]
"""

import argparse

from sqlalchemy import select

from app.database import SessionLocal
from app.models.deal import ReservationRecord
from app.models.listing import ListingRecord
from app.models.social import FavouriteRecord
from app.models.user import UserRecord
from app.services.feature_loader import FeatureLoader
from app.services.recommendation_service import RecommendationService

ENOUGH = 4  # liked items, so that some are left to learn from


def liked_by(db, user_id: int) -> list[int]:
    """Still for sale, newest liking first."""
    found = {}
    for table, person in ((FavouriteRecord, FavouriteRecord.user_id), (ReservationRecord, ReservationRecord.buyer_id)):
        for listing_id, when in db.execute(select(table.listing_id, table.created_at).where(person == user_id)):
            found[listing_id] = max(str(when), found.get(listing_id, ""))
    visible = set(db.scalars(FeatureLoader(db).visible(user_id).where(ListingRecord.id.in_(found)).with_only_columns(ListingRecord.id)))
    return sorted((i for i in found if i in visible), key=lambda i: found[i], reverse=True)


def evaluate(db, *, top: int, people: int) -> dict[str, float]:
    service = RecommendationService(db)
    hits = {"recommended": 0, "newest": 0}
    hidden_items = tested = 0
    for user in db.scalars(select(UserRecord).where(UserRecord.deleted_at.is_(None)).order_by(UserRecord.id.desc())):
        liked = liked_by(db, user.id)
        if len(liked) < ENOUGH:
            continue
        hidden = frozenset(liked[: max(1, len(liked) // 4)])
        known = set(liked) - hidden
        _, feed = service.calculate(user, without=hidden)
        newest = db.scalars(
            FeatureLoader(db)
            .visible(user.id)
            .with_only_columns(ListingRecord.id)
            .where(ListingRecord.id.not_in(known))
            .order_by(ListingRecord.created_at.desc(), ListingRecord.id.desc())
            .limit(top)
        )
        first = [i for i, _ in feed if i not in known][:top]
        hits["recommended"] += len(hidden & set(first))
        hits["newest"] += len(hidden & set(newest))
        hidden_items += len(hidden)
        tested += 1
        if tested == people:
            break
    share = {name: n / hidden_items if hidden_items else 0.0 for name, n in hits.items()}
    return {"people": tested, "hidden": hidden_items, **share}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--top", type=int, default=20)
    parser.add_argument("--people", type=int, default=200)
    args = parser.parse_args()
    with SessionLocal() as db:
        found = evaluate(db, top=args.top, people=args.people)
    print(f"People with at least {ENOUGH} liked items: {found['people']}; hidden items: {found['hidden']}")
    if found["people"] < 30:
        print("Fewer than 30 people: too few to conclude anything.")
    print(f"Found again among the first {args.top}: recommendations {found['recommended']:.0%}, newest first {found['newest']:.0%}")


if __name__ == "__main__":
    main()
