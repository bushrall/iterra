"""Picked for you.

From what somebody did to a feed, in steps that can each be tested:

1. `signals`: their saved items, purchases, reservations, visits and feedback.
2. preferences.build: what they seem to like, recent actions first.
3. `_candidates`: a few hundred items from several sources.
4. `_score`: how well each one fits, as a sum of weighted parts.
5. `_arrange`: the order, without ten times the same thing or the same seller.

Nothing is trained and nothing leaves the server. The preferences and the feed
are stored and reused until something important happens or a while has passed,
so opening the page does not calculate everything again. Somebody new has few
signals: their score then comes from what they chose at the start, their
wilaya, and what is popular and recent. Nothing switches from one mode to the
other: the personal parts simply grow.
"""

import math
import secrets
from collections import Counter
from dataclasses import asdict
from datetime import timedelta

from sqlalchemy import delete, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.core.config import get_settings
from app.core.errors import conflict, invalid
from app.models.deal import ReservationRecord
from app.models.listing import ListingRecord
from app.models.social import FavouriteRecord
from app.models.taste import FeedbackRecord, InterestRecord, LinkRecord, SearchRecord, TasteRecord
from app.models.user import UserRecord
from app.repositories.listing_repository import ListingRepository
from app.repositories.taste_repository import mark_outdated
from app.repositories.user_repository import UserRepository
from app.schemas.taste import Activity, Recommendation, RecommendationPage
from app.services import preferences as taste
from app.services import similarity
from app.services.feature_loader import FeatureLoader
from app.services.listing_features import Features, nearness, words
from app.services.listing_service import ListingService
from app.services.preferences import Preferences, Signal

# Each part goes from 0 to 1 (or from -1 when something can be disliked).
DEFAULT_WEIGHTS: dict[str, float] = {
    "likeness": 3.0,  # to an item this person liked
    "section": 2.0,
    "category": 1.2,
    "together": 1.5,  # people who liked the same also liked this
    "search": 1.5,
    "price": 0.8,
    "size": 0.6,
    "brand": 0.5,
    "color": 0.3,
    "condition": 0.2,
    "near": 0.6,
    "fresh": 0.7,
    "popular": 0.6,
    "quality": 0.3,
    "seen": -0.8,  # shown several times and never opened
    "disliked": -3.0,  # like something this person does not want
}

FEED_LENGTH = 200
CANDIDATES = 120  # from each source at most
FEED_AGE = timedelta(minutes=30)
KEPT_SEARCHES = 40
DISCOVERY_EVERY = 7
# Parts too small to be the reason somebody sees an item.
WORTH_SAYING = 0.25


class RecommendationService:
    def __init__(self, db: Session) -> None:
        self._db = db
        self._loader = FeatureLoader(db)
        self._listings = ListingService(ListingRepository(db))
        self._weights = {**DEFAULT_WEIGHTS, **get_settings().recommendation_weights}

    # ---- What happened ----
    def record(self, user: UserRecord, activity: Activity) -> None:
        UserRepository(self._db).lock(user.id)  # two calls of one person add up
        now = utcnow()
        ids = {a.listing_id for a in activity.listings}
        # Somebody's own items say nothing about what they look for.
        real = set(
            self._db.scalars(
                select(ListingRecord.id).where(
                    ListingRecord.id.in_(ids), or_(ListingRecord.owner_id.is_(None), ListingRecord.owner_id != user.id)
                )
            )
        )
        rows = {
            r.listing_id: r
            for r in self._db.scalars(
                select(InterestRecord).where(InterestRecord.user_id == user.id, InterestRecord.listing_id.in_(ids))
            )
        }
        for a in activity.listings:
            if a.listing_id not in real:
                continue
            row = rows.get(a.listing_id)
            if row is None:
                row = InterestRecord(user_id=user.id, listing_id=a.listing_id, impressions=0, views=0, seconds=0)
                rows[a.listing_id] = row
                self._db.add(row)
            if a.shown:
                row.impressions = min(row.impressions + a.shown, 1_000_000)
                row.last_shown_at = now
            if a.opened or a.seconds:
                row.views = min(row.views + a.opened, 1_000_000)
                row.seconds = min(row.seconds + a.seconds, 1_000_000)
                row.last_viewed_at = now
        for s in activity.searches:
            self._db.add(SearchRecord(user_id=user.id, created_at=now, **s.model_dump()))
        if activity.searches:
            self._db.flush()
            kept = (
                select(SearchRecord.id)
                .where(SearchRecord.user_id == user.id)
                .order_by(SearchRecord.id.desc())
                .limit(KEPT_SEARCHES)
            )
            self._db.execute(
                delete(SearchRecord).where(SearchRecord.user_id == user.id, SearchRecord.id.not_in(kept.scalar_subquery()))
            )
        self._db.commit()

    def give_feedback(self, user: UserRecord, listing_id: int, kind: str) -> None:
        self._listings.read(listing_id, user.id)
        row = self._db.get(FeedbackRecord, (user.id, listing_id))
        if row is None:
            self._db.add(FeedbackRecord(user_id=user.id, listing_id=listing_id, kind=kind))
        else:
            row.kind, row.created_at = kind, utcnow()
        mark_outdated(self._db, user.id)
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()  # a double tap

    def withdraw_feedback(self, user: UserRecord, listing_id: int) -> None:
        self._db.execute(
            delete(FeedbackRecord).where(FeedbackRecord.user_id == user.id, FeedbackRecord.listing_id == listing_id)
        )
        mark_outdated(self._db, user.id)
        self._db.commit()

    def forget(self, user_id: int) -> None:
        """Everything recorded for the recommendations (the caller commits)."""
        for table in (InterestRecord, SearchRecord, FeedbackRecord, TasteRecord):
            self._db.execute(delete(table).where(table.user_id == user_id))

    # ---- Reading the feed ----
    def page(self, user: UserRecord, *, cursor: str | None, limit: int, refresh: bool) -> RecommendationPage:
        row = self._db.get(TasteRecord, user.id)
        if cursor is None:
            if refresh or row is None or row.stale or utcnow() - as_utc(row.computed_at) > FEED_AGE:
                row = self._renew(user)
            start = 0
        else:
            feed_id, _, position = cursor.partition(":")
            if not position.isdigit():
                raise invalid("bad_cursor", "Unknown page.")
            if row is None or row.feed_id != feed_id:
                raise conflict("feed_changed", "The feed was renewed. Start again from the first page.")
            start = int(position)
        items: list[Recommendation] = []
        # Checked again for every page: an item may be sold, removed or its
        # seller blocked since the feed was made.
        dismissed = self._dismissed(user.id)
        while len(items) < limit and start < len(row.feed):
            part = row.feed[start : start + limit - len(items)]
            start += len(part)
            wanted = [i for i, _ in part if i not in dismissed]
            allowed = self._db.scalars(self._loader.visible(user.id).where(ListingRecord.id.in_(wanted)))
            views = {v.id: v for v in self._listings.views(allowed)}
            items += [Recommendation(listing=views[i], reason=reason) for i, reason in part if i in views]
        return RecommendationPage(
            items=items,
            next_cursor=f"{row.feed_id}:{start}" if start < len(row.feed) else None,
            personal=row.preferences.get("confidence", 0) >= 0.3,
        )

    def _dismissed(self, user_id: int) -> set[int]:
        return set(
            self._db.scalars(
                select(FeedbackRecord.listing_id).where(
                    FeedbackRecord.user_id == user_id, FeedbackRecord.kind.in_(("not_interested", "less"))
                )
            )
        )

    def _renew(self, user: UserRecord) -> TasteRecord:
        likes, feed = self.calculate(user)
        values = {
            "preferences": asdict(likes),
            "feed": [[i, reason] for i, reason in feed],
            "feed_id": secrets.token_hex(6),
            "stale": False,
            "computed_at": utcnow(),
        }
        row = self._db.get(TasteRecord, user.id)
        if row is None:
            row = TasteRecord(user_id=user.id, **values)
            self._db.add(row)
        else:
            for name, value in values.items():
                setattr(row, name, value)
        try:
            self._db.commit()
        except IntegrityError:  # the same page opened twice at the same time
            self._db.rollback()
            row = self._db.get(TasteRecord, user.id)
            assert row is not None
        return row

    # ---- Calculating it ----
    def calculate(self, user: UserRecord, *, without: frozenset[int] = frozenset()) -> tuple[Preferences, list[tuple[int, str]]]:
        """The preferences and the feed. `without`: actions on these listings
        are left out (to check the recommendations against what somebody
        really did, see scripts/evaluate_recommendations.py)."""
        now = utcnow()
        signals, seen = self.signals(user.id, now)
        signals = [s for s in signals if s.listing_id not in without]
        acted_on = list(self._db.scalars(select(ListingRecord).where(ListingRecord.id.in_({s.listing_id for s in signals}))))
        known = self._loader.of(acted_on)
        searches = list(
            self._db.scalars(
                select(SearchRecord).where(SearchRecord.user_id == user.id).order_by(SearchRecord.id.desc()).limit(KEPT_SEARCHES)
            )
        )
        likes = taste.build(signals, known, searches, user.interests, user.wilaya_id, now)
        links = self._links(likes, known)
        # Not again: what this person reserved, bought or does not want.
        done = {s.listing_id for s in signals if s.origin == "purchased" or s.weight < 0}
        candidates = [c for c in self._candidates(user.id, likes, links) if c.id not in done]
        details = self._loader.of(candidates)
        saves = self._save_counts([c.id for c in candidates])
        scored = []
        for c in candidates:
            parts = self._score(c, details[c.id], likes, known, links, saves.get(c.id, 0), seen.get(c.id, 0), now)
            scored.append((sum(parts.values()), c, details[c.id], _reason(parts, details[c.id], likes, known)))
        scored.sort(key=lambda x: (-x[0], -x[1].id))
        return likes, self._arrange(scored, likes)

    def signals(self, user_id: int, now) -> tuple[list[Signal], dict[int, int]]:
        """Every action worth something, and how often an item was shown for
        nothing."""
        signals = [
            Signal(listing_id, "saved", taste.faded(taste.SAVED, when, now))
            for listing_id, when in self._db.execute(
                select(FavouriteRecord.listing_id, FavouriteRecord.created_at).where(FavouriteRecord.user_id == user_id)
            )
        ]
        for listing_id, status, when in self._db.execute(
            select(ReservationRecord.listing_id, ReservationRecord.status, ReservationRecord.created_at).where(
                ReservationRecord.buyer_id == user_id
            )
        ):
            weight = taste.BOUGHT if status == "completed" else taste.RESERVED
            origin = "purchased" if status in ("completed", "active", "pending") else "viewed"
            signals.append(Signal(listing_id, origin, taste.faded(weight, when, now)))
        feedback = {"more": taste.MORE, "less": taste.LESS, "not_interested": taste.NOT_INTERESTED}
        for listing_id, kind, when in self._db.execute(
            select(FeedbackRecord.listing_id, FeedbackRecord.kind, FeedbackRecord.created_at).where(
                FeedbackRecord.user_id == user_id
            )
        ):
            signals.append(Signal(listing_id, "liked", taste.faded(feedback[kind], when, now)))
        ignored: dict[int, int] = {}
        for row in self._db.scalars(
            select(InterestRecord)
            .where(InterestRecord.user_id == user_id)
            .order_by(func.coalesce(InterestRecord.last_viewed_at, InterestRecord.last_shown_at).desc())
            .limit(500)
        ):
            weight = taste.view_weight(row.views, row.seconds)
            if weight and row.last_viewed_at is not None:
                signals.append(Signal(row.listing_id, "viewed", taste.faded(weight, row.last_viewed_at, now)))
            elif not row.views:
                ignored[row.listing_id] = row.impressions
        return signals, ignored

    def _links(self, likes: Preferences, known: dict[int, Features]) -> dict[str, dict[str, float]]:
        """What people with the same likings also like, by item and section."""
        found: dict[str, dict[str, float]] = {"item": {}, "section": {}}
        liked = {
            "item": {str(i): min(1.0, w / taste.SAVED) for i, _, w in likes.anchors},
            "section": {s: w for s, w in likes.sections.items() if w > 0.3},
        }
        for kind, sources in liked.items():
            for row in self._db.scalars(
                select(LinkRecord).where(LinkRecord.kind == kind, LinkRecord.source.in_(list(sources)))
            ):
                value = row.score * sources[row.source]
                found[kind][row.target] = max(found[kind].get(row.target, 0.0), value)
        return found

    def _candidates(self, user_id: int, likes: Preferences, links: dict[str, dict[str, float]]) -> list[ListingRecord]:
        newest = (ListingRecord.created_at.desc(), ListingRecord.id.desc())
        base = self._loader.visible(user_id)
        found: dict[int, ListingRecord] = {}

        def take(query, limit: int = CANDIDATES) -> None:
            for listing in self._db.scalars(query.limit(limit)):
                found.setdefault(listing.id, listing)

        def best(values: dict[str, float], count: int) -> list[str]:
            return [k for k, v in sorted(values.items(), key=lambda x: (-x[1], x[0])) if v > 0][:count]

        take(base.order_by(*newest))
        if sections := best(likes.sections, 6):
            take(base.where(ListingRecord.section.in_(sections)).order_by(*newest))
        for category in best(likes.categories, 4):
            take(base.where(ListingRecord.category_id == category).order_by(*newest), CANDIDATES // 2)
        if wilayas := best(likes.wilayas, 3):
            take(base.where(ListingRecord.wilaya_id.in_(wilayas)).order_by(*newest), CANDIDATES // 2)
        if items := best(links["item"], 60):
            take(base.where(ListingRecord.id.in_([int(i) for i in items])))
        if sections := best(links["section"], 4):
            take(base.where(ListingRecord.section.in_(sections)).order_by(*newest), CANDIDATES // 3)
        for asked, _ in likes.searches[:4]:
            match = or_(*(ListingRecord.title.icontains(word, autoescape=True) for word in asked[:5]))
            take(base.where(match).order_by(*newest), CANDIDATES // 4)
        saves = (
            select(FavouriteRecord.listing_id, func.count().label("n")).group_by(FavouriteRecord.listing_id).subquery()
        )
        take(base.join(saves, saves.c.listing_id == ListingRecord.id).order_by(saves.c.n.desc(), *newest), CANDIDATES // 3)
        return list(found.values())

    def _save_counts(self, listing_ids: list[int]) -> dict[int, int]:
        return ListingRepository(self._db).favourite_counts(listing_ids)

    def _score(
        self,
        listing: ListingRecord,
        f: Features,
        likes: Preferences,
        known: dict[int, Features],
        links: dict[str, dict[str, float]],
        saves: int,
        ignored: int,
        now,
    ) -> dict[str, float]:
        alike, _ = _closest(f, likes, known)
        disliked = max((_kinship(known[i], f) for i in likes.disliked if i in known), default=0.0)
        price, sure = likes.prices.get(f.category, (0.0, 0.0))
        condition, condition_sure = likes.condition or (0.0, 0.0)
        title = words(listing.title, *(line.get("value", {}).get("en", "") for line in listing.attributes))
        searched = max((min(1.0, w) * len(title & set(asked)) / len(asked) for asked, w in likes.searches), default=0.0)
        age = max(0.0, (now - as_utc(listing.created_at)).total_seconds() / 86400)
        together = max(links["item"].get(str(listing.id), 0.0), 0.6 * links["section"].get(f.section or "", 0.0))
        parts = {
            "likeness": alike,
            "section": likes.sections.get(f.section or "", 0.0),
            "category": likes.categories.get(f.category, 0.0),
            "together": together,
            "search": searched,
            # Within a third of the usual price: all of it. Nothing from three times.
            "price": sure * max(0.0, 1 - max(0.0, abs(math.log(max(1, f.price)) - price) - 0.3) / 0.8),
            "size": max((likes.sizes.get(f"{f.category}|{s}", 0.0) for s in f.sizes), default=0.0),
            "brand": likes.brands.get(f.brand, 0.0) if f.brand else 0.0,
            "color": max((likes.colors.get(c, 0.0) for c in f.colors), default=0.0),
            "condition": condition_sure * (1 - abs(f.condition - condition) / 4),
            "near": max((v * nearness(w, f.wilaya) for w, v in likes.wilayas.items()), default=0.0),
            "fresh": 0.5 ** (age / 14),
            "popular": saves / (saves + 5),
            "quality": min(len(listing.image_refs), 3) / 6 + min(len(listing.description), 200) / 400,
            "seen": min(1.0, max(0, ignored - 2) / 8),
            "disliked": max(0.0, disliked - 0.5) * 2,
        }
        return {name: self._weights[name] * value for name, value in parts.items()}

    @staticmethod
    def _arrange(scored: list[tuple[float, ListingRecord, Features, str]], likes: Preferences) -> list[tuple[int, str]]:
        """The best first, each one a little less welcome for every similar
        item or item of the same seller just above it. Now and then something
        from outside this person's habits takes the place."""
        waiting = scored[: FEED_LENGTH * 2]
        usual = {c for c, v in sorted(likes.categories.items(), key=lambda x: -x[1])[:2] if v > 0.3}
        order: list[tuple[int, str]] = []
        placed: list[Features] = []
        titles: set[tuple[int | None, str]] = set()
        while waiting and len(order) < FEED_LENGTH:
            recent = placed[-9:]
            sellers = Counter(p.owner_id for p in recent)
            sections = Counter((p.category, p.section) for p in recent)
            items = Counter((p.section, p.item) for p in recent if p.item)

            def worth(entry) -> float:
                score, _, f, _ = entry
                return (
                    score
                    - (0.6 * sellers[f.owner_id] if sellers[f.owner_id] < 2 else 100)
                    - 0.15 * sections[(f.category, f.section)]
                    - 0.15 * items[(f.section, f.item)]
                )

            pool = waiting
            discovery = bool(usual) and len(order) % DISCOVERY_EVERY == DISCOVERY_EVERY - 1
            if discovery:
                pool = [e for e in waiting if e[2].category not in usual] or waiting
                discovery = pool is not waiting
            chosen = max(pool, key=worth)
            waiting = [e for e in waiting if e is not chosen]
            _, listing, f, reason = chosen
            # The same item published twice by the same person appears once.
            title = (listing.owner_id, " ".join(listing.title.split()).casefold())
            if title in titles:
                continue
            titles.add(title)
            order.append((listing.id, "discovery" if discovery and reason in ("new", "popular", "wilaya") else reason))
            placed.append(f)
        return order


def _kinship(a: Features, b: Features) -> float:
    match = similarity.compare(a, b, similarity.DEFAULT_WEIGHTS)
    return match.score if match.tier in ("very_close", "strong", "related") else 0.0


def _closest(f: Features, likes: Preferences, known: dict[int, Features]) -> tuple[float, str]:
    """How much this resembles something this person liked, and what they did
    with that."""
    found = [
        (_kinship(known[i], f) * min(1.0, weight / taste.SAVED), origin)
        for i, origin, weight in likes.anchors
        if i in known and i != f.listing_id
    ]
    return max(found, default=(0.0, "viewed"))


def _reason(parts: dict[str, float], f: Features, likes: Preferences, known: dict[int, Features]) -> str:
    """The part that counted most, among those that can be said simply."""
    names = ("likeness", "together", "search", "section", "category", "near", "popular")
    name, value = max(((n, parts[n]) for n in names), key=lambda x: (x[1], x[0]))
    if value < WORTH_SAYING:
        return "new"
    match name:
        case "likeness":
            return _closest(f, likes, known)[1]
        case "together":
            return "similar_people"
        case "search":
            return "searched"
        case "category" if f.category in likes.chosen and likes.confidence < 0.5:
            return "interests"
        case "section" | "category":
            return "section"
        case "near":
            return "wilaya"
    return "popular"

