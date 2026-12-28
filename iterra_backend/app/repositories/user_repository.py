"""Database access for accounts, sessions and public reputation."""

from collections.abc import Iterable

from sqlalchemy import delete, func, or_, select, union
from sqlalchemy.orm import Session

from app.core.clock import utcnow
from app.models.deal import HandoverRecord, ReservationRecord, ReviewRecord
from app.models.listing import ListingRecord
from app.models.social import BlockRecord
from app.models.user import AuthSessionRecord, UserRecord


def blocked_with(user_id: int):
    """Ids of the people this person blocked or was blocked by (a subquery)."""
    return union(
        select(BlockRecord.blocked_id).where(BlockRecord.blocker_id == user_id),
        select(BlockRecord.blocker_id).where(BlockRecord.blocked_id == user_id),
    )


def suspended_ids():
    """Ids of the accounts suspended at this moment (a subquery)."""
    return select(UserRecord.id).where(
        UserRecord.suspended_at.is_not(None),
        or_(UserRecord.suspended_until.is_(None), UserRecord.suspended_until > utcnow()),
    )


class UserRepository:
    def __init__(self, db: Session) -> None:
        self._db = db

    def by_id(self, user_id: int, *, include_deleted: bool = False) -> UserRecord | None:
        user = self._db.get(UserRecord, user_id)
        if user is None or (user.deleted_at is not None and not include_deleted):
            return None
        return user

    def by_ids(self, user_ids: Iterable[int]) -> list[UserRecord]:
        """Deleted accounts included: their conversations and sales remain."""
        return list(self._db.scalars(select(UserRecord).where(UserRecord.id.in_(set(user_ids)))))

    def lock(self, user_id: int) -> UserRecord:
        return self._db.scalars(
            select(UserRecord).where(UserRecord.id == user_id).with_for_update(key_share=True).execution_options(populate_existing=True)
        ).one()

    def by_email(self, email: str) -> UserRecord | None:
        return self._db.scalar(select(UserRecord).where(UserRecord.email == email))

    def by_google_sub(self, sub: str) -> UserRecord | None:
        return self._db.scalar(select(UserRecord).where(UserRecord.google_sub == sub))

    def username_taken(self, username: str) -> bool:
        return self._db.scalar(select(UserRecord.id).where(UserRecord.username == username)) is not None

    # ---- Sessions ----
    def session_by_hash(self, token_hash: str) -> tuple[AuthSessionRecord, UserRecord] | None:
        row = self._db.execute(
            select(AuthSessionRecord, UserRecord)
            .join(UserRecord, UserRecord.id == AuthSessionRecord.user_id)
            .where(AuthSessionRecord.token_hash == token_hash, UserRecord.deleted_at.is_(None))
        ).first()
        return (row[0], row[1]) if row else None

    def delete_sessions(self, user_id: int, *, keep: int | None = None) -> None:
        query = delete(AuthSessionRecord).where(AuthSessionRecord.user_id == user_id)
        if keep is not None:
            query = query.where(AuthSessionRecord.id != keep)
        self._db.execute(query)

    # ---- Reputation (always computed from the verified records) ----
    def rating_counts(self, user_ids: Iterable[int]) -> dict[int, dict[int, int]]:
        rows = self._db.execute(
            select(ReviewRecord.subject_id, ReviewRecord.rating, func.count())
            .where(ReviewRecord.subject_id.in_(set(user_ids)))
            .group_by(ReviewRecord.subject_id, ReviewRecord.rating)
        )
        result: dict[int, dict[int, int]] = {}
        for user_id, rating, count in rows:
            result.setdefault(user_id, {})[rating] = count
        return result

    def handover_counts(self, user_ids: Iterable[int]) -> dict[int, int]:
        ids = set(user_ids)
        result: dict[int, int] = {}
        for column in (HandoverRecord.buyer_id, HandoverRecord.seller_id):
            rows = self._db.execute(
                select(column, func.count())
                .where(column.in_(ids), HandoverRecord.completed_at.is_not(None))
                .group_by(column)
            )
            for user_id, count in rows:
                result[user_id] = result.get(user_id, 0) + count
        return result

    def listing_count(self, user_id: int, statuses: tuple[str, ...]) -> int:
        return (
            self._db.scalar(
                select(func.count())
                .select_from(ListingRecord)
                .where(ListingRecord.owner_id == user_id, ListingRecord.status.in_(statuses))
            )
            or 0
        )

    def units_sold(self, user_id: int) -> int:
        """Units this person handed over as a seller."""
        return (
            self._db.scalar(
                select(func.sum(ReservationRecord.quantity))
                .join(ListingRecord, ListingRecord.id == ReservationRecord.listing_id)
                .where(ListingRecord.owner_id == user_id, ReservationRecord.status == "completed")
            )
            or 0
        )

    # ---- Blocks ----
    def is_blocked_between(self, a: int, b: int) -> bool:
        return (
            self._db.scalar(
                select(BlockRecord.blocker_id).where(
                    or_(
                        (BlockRecord.blocker_id == a) & (BlockRecord.blocked_id == b),
                        (BlockRecord.blocker_id == b) & (BlockRecord.blocked_id == a),
                    )
                )
            )
            is not None
        )

    def hidden_from(self, user_id: int) -> set[int]:
        """The people this person must not see, in either direction."""
        rows = self._db.execute(
            select(BlockRecord.blocker_id, BlockRecord.blocked_id).where(
                or_(BlockRecord.blocker_id == user_id, BlockRecord.blocked_id == user_id)
            )
        )
        return {a if b == user_id else b for a, b in rows}

    def blocked_by(self, user_id: int) -> list[int]:
        return list(
            self._db.scalars(
                select(BlockRecord.blocked_id)
                .where(BlockRecord.blocker_id == user_id)
                .order_by(BlockRecord.created_at.desc())
            )
        )
