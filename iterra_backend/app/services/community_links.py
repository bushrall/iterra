""""People who liked this also liked that", calculated in the background.

For two items (or two sections), the share of people who liked both. A pair
counts only when several different people did, and nothing at all is calculated
while the community is too small: a pattern of two people is a coincidence,
and would say what somebody in particular likes.
"""

from collections import Counter, defaultdict
from collections.abc import Iterable
from datetime import timedelta
from itertools import combinations

from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.core.config import get_settings
from app.models.deal import ReservationRecord
from app.models.listing import ListingRecord
from app.models.social import FavouriteRecord
from app.models.taste import InterestRecord, LinkRecord
from app.services.preferences import view_weight

SINCE = timedelta(days=180)
# The latest likings of one person: a few people who save everything must not
# decide for the others, nor make this slow.
PER_PERSON = 60
PER_SOURCE = 20


class CommunityLinks:
    def __init__(self, db: Session) -> None:
        self._db = db

    def renew(self) -> int:
        """Replaces every link. Returns how many there are."""
        settings = get_settings()
        likes = self._likes()
        links: list[LinkRecord] = []
        if len(likes) >= settings.recommendation_min_community:
            ids = {i for liked in likes.values() for i in liked}
            rows = self._db.execute(select(ListingRecord.id, ListingRecord.section).where(ListingRecord.id.in_(ids)))
            sections = {i: s for i, s in rows if s}
            people = settings.recommendation_min_people
            links += _pairs("item", (map(str, liked) for liked in likes.values()), people)
            links += _pairs("section", ({sections[i] for i in liked if i in sections} for liked in likes.values()), people)
        self._db.execute(delete(LinkRecord))
        self._db.add_all(links)
        self._db.commit()
        return len(links)

    def _likes(self) -> dict[int, list[int]]:
        """What each person liked: saved, reserved or looked at closely."""
        since = utcnow() - SINCE
        found: defaultdict[int, dict[int, object]] = defaultdict(dict)
        saved = select(FavouriteRecord.user_id, FavouriteRecord.listing_id, FavouriteRecord.created_at).where(
            FavouriteRecord.created_at > since
        )
        reserved = select(ReservationRecord.buyer_id, ReservationRecord.listing_id, ReservationRecord.created_at).where(
            ReservationRecord.created_at > since
        )
        for query in (saved, reserved):
            for user_id, listing_id, when in self._db.execute(query):
                found[user_id][listing_id] = when
        viewed = select(
            InterestRecord.user_id,
            InterestRecord.listing_id,
            InterestRecord.last_viewed_at,
            InterestRecord.views,
            InterestRecord.seconds,
        ).where(InterestRecord.last_viewed_at > since)
        for user_id, listing_id, when, views, seconds in self._db.execute(viewed):
            if view_weight(views, seconds) >= 1:
                found[user_id].setdefault(listing_id, when)
        return {
            user: sorted(liked, key=lambda i: str(liked[i]), reverse=True)[:PER_PERSON]
            for user, liked in found.items()
            if len(liked) >= 2
        }


def _pairs(kind: str, baskets: Iterable[Iterable[str]], min_people: int) -> list[LinkRecord]:
    alone: Counter[str] = Counter()
    both: Counter[tuple[str, str]] = Counter()
    for basket in baskets:
        liked = sorted(set(basket))
        alone.update(liked)
        both.update(combinations(liked, 2))
    best: defaultdict[str, list[tuple[float, str, int]]] = defaultdict(list)
    for (a, b), people in both.items():
        if people < min_people:
            continue
        score = people / (alone[a] * alone[b]) ** 0.5
        best[a].append((score, b, people))
        best[b].append((score, a, people))
    return [
        LinkRecord(kind=kind, source=source, target=target, score=round(score, 4), people=people)
        for source, targets in best.items()
        for score, target, people in sorted(targets, reverse=True)[:PER_SOURCE]
    ]
