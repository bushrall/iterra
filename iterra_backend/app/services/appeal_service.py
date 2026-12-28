"""Decisions about somebody, and their appeals against them. An appeal changes
nothing by itself: the owner answers it, see ModerationService."""

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.errors import conflict, not_found
from app.models.listing import ListingRecord
from app.models.moderation import AppealRecord, ModerationActionRecord
from app.models.user import UserRecord
from app.schemas.moderation import AppealRead, NoticeRead
from app.services.appeal_rules import APPEALABLE, can_appeal, last_suspension
from app.services.notification_service import NotificationService

_TOLD = (*APPEALABLE, "reinstate", "restore_listing")


class AppealService:
    def __init__(self, db: Session) -> None:
        self._db = db

    def notices(self, user_id: int) -> list[NoticeRead]:
        actions = self._db.scalars(
            select(ModerationActionRecord)
            .where(ModerationActionRecord.user_id == user_id, ModerationActionRecord.action.in_(_TOLD))
            .order_by(ModerationActionRecord.id.desc())
            .limit(50)
        ).all()
        appeals = {
            a.action_id: a
            for a in self._db.scalars(select(AppealRecord).where(AppealRecord.action_id.in_([x.id for x in actions])))
        }
        titles = dict(
            self._db.execute(
                select(ListingRecord.id, ListingRecord.title).where(ListingRecord.id.in_({a.listing_id for a in actions}))
            ).all()
        )
        about_listing = ("remove_listing", "restore_listing")
        return [
            NoticeRead(
                id=a.id,
                action=a.action,
                reason=a.reason or "other",
                # Which listing led to a warning would tell who reported it.
                listing_id=a.listing_id if a.action in about_listing else None,
                listing_title=titles.get(a.listing_id) if a.action in about_listing else None,
                until=a.until,
                created_at=a.created_at,
                appeal=AppealRead.model_validate(appeals[a.id]) if a.id in appeals else None,
                can_appeal=a.id not in appeals and can_appeal(a),
            )
            for a in actions
        ]

    def appeal(self, user: UserRecord, action_id: int, message: str, *, owner: UserRecord | None) -> AppealRead:
        action = self._db.get(ModerationActionRecord, action_id)
        if action is None or action.user_id != user.id or action.action not in APPEALABLE:
            raise not_found("Decision")
        already = conflict("already_appealed", "You already appealed this decision.")
        if self._db.scalar(select(AppealRecord.id).where(AppealRecord.action_id == action_id)) is not None:
            raise already
        if not can_appeal(action):
            raise conflict("appeal_too_late", "The time to appeal has passed.")
        record = AppealRecord(action_id=action_id, user_id=user.id, message=message)
        self._db.add(record)
        if owner is not None:
            NotificationService(self._db).notify(owner.id, "appeal_received")
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()
            raise already from None
        return AppealRead.model_validate(record)

    def appeal_suspension(self, user: UserRecord, message: str, *, owner: UserRecord | None) -> AppealRead:
        """From somebody who cannot sign in, but proved who they are."""
        action = last_suspension(self._db, user.id) if user.is_suspended() else None
        if action is None:
            raise not_found("Decision")
        return self.appeal(user, action.id, message, owner=owner)
