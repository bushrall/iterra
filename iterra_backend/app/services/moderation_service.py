"""What the moderators see and decide.

Every route that leads here checks on the server that the caller is a
moderator (see get_moderator), and what only the owner may do is checked
again here. Every decision is a person's: it is recorded with its author, its
reason and what it changed, and nothing is ever deleted from that record.
"""

from collections.abc import Callable, Iterable
from datetime import datetime, timedelta

from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.clock import as_utc, iso, utcnow
from app.core.errors import conflict, forbidden, invalid, not_found
from app.models.listing import ListingRecord
from app.models.moderation import AppealRecord, ModerationActionRecord
from app.models.social import ReportRecord
from app.models.user import UserRecord
from app.repositories.listing_repository import ListingRepository
from app.repositories.user_repository import UserRepository, suspended_ids
from app.schemas.moderation import (
    AccountState,
    ActionPage,
    ActionRead,
    AdminAppeal,
    AdminAppealPage,
    AdminReport,
    AdminReportDetail,
    AdminReportPage,
    AppealDecision,
    AppealRead,
    Decision,
    Overview,
    ReportedAccount,
    ReportedListing,
)
from app.schemas.social import ReportRead
from app.services.account_service import AccountService
from app.services.appeal_rules import APPEAL_DAYS
from app.services.listing_service import ListingService
from app.services.notices import notice_email
from app.services.notification_service import NotificationService
from app.services.stock_service import StockService
from app.services.upload_registry import UploadRegistry
from app.services.user_service import UserService

STATUSES = ("submitted", "under_review", "action_required", "resolved", "dismissed")
# The state of the report after each decision. Not listed: unchanged.
_AFTER = {
    "review": "under_review",
    "flag": "action_required",
    "dismiss": "dismissed",
    "resolve": "resolved",
    "warn": "resolved",
    "remove_listing": "resolved",
    "restrict": "resolved",
    "suspend": "resolved",
    "disable": "resolved",
}
_ON_ACCOUNT = ("warn", "restrict", "suspend", "disable", "reinstate")
_TOLD_WHY = ("warn", "remove_listing", "restrict", "suspend", "disable")
_TOLD_AS = {
    "warn": "account_warning",
    "remove_listing": "listing_taken_down",
    "restrict": "account_restricted",
    "suspend": "account_suspended",
    "disable": "account_disabled",
    "reinstate": "account_reinstated",
}
OWNER_ONLY = ("suspend", "disable", "reinstate")
APPEAL_STATUSES = ("submitted", "under_review", "accepted", "rejected")

# The rule each reason of a report is about, unless the moderator says another.
_RULE_OF = {
    "misleading": "misleading",
    "incorrect_info": "misleading",
    "not_as_described": "misleading",
    "deceptive": "misleading",
    "prohibited": "prohibited",
    "prohibited_item": "prohibited",
    "suspicious_seller": "fraud",
    "fraud": "fraud",
    "scam": "fraud",
    "spam": "spam",
    "spam_duplicate": "spam",
    "duplicate": "spam",
    "harassment": "harassment",
    "impersonation": "impersonation",
    "inappropriate": "inappropriate",
    "offensive": "inappropriate",
}

# Sends an email: address, then the arguments of EmailSender.send.
Mail = Callable[[str, dict[str, str]], None]


class ModerationService:
    def __init__(self, db: Session, users: UserService, *, mail: Mail | None = None) -> None:
        self._db = db
        self._users = users
        # Sent only once the decision is stored.
        self._mail = mail
        self._letters: list[tuple[str, dict[str, str]]] = []
        self._listings = ListingService(ListingRepository(db))
        self._notifications = NotificationService(db)

    # ---- Reading ----
    def overview(self) -> Overview:
        counts = self._counts()
        waiting = self._appeal_counts()
        appeals_waiting = waiting["submitted"] + waiting["under_review"]
        now = utcnow()
        restricted = self._db.scalar(
            select(func.count()).select_from(UserRecord).where(UserRecord.restricted_until > now, UserRecord.deleted_at.is_(None))
        )
        suspended = self._db.scalar(
            select(func.count())
            .select_from(UserRecord)
            .where(UserRecord.id.in_(suspended_ids()), UserRecord.deleted_at.is_(None))
        )
        latest = list(self._db.scalars(select(ReportRecord).order_by(ReportRecord.id.desc()).limit(200)))
        owners = self._owners(latest)
        accounts: dict[int, list[ReportRecord]] = {}
        listings: dict[int, list[ReportRecord]] = {}
        for r in latest:
            subject = r.user_id or owners.get(r.listing_id or 0)
            if subject:
                accounts.setdefault(subject, []).append(r)
            if r.listing_id and r.target == "listing":
                listings.setdefault(r.listing_id, []).append(r)
        some_accounts, some_listings = list(accounts)[:6], list(listings)[:6]
        people = self._users.public_users(some_accounts)
        items = self._listings.by_ids(some_listings)
        return Overview(
            reports=counts,
            total_reports=sum(counts.values()),
            appeals_waiting=appeals_waiting,
            outstanding=counts["submitted"] + counts["under_review"] + counts["action_required"] + appeals_waiting,
            restricted_accounts=restricted or 0,
            suspended_accounts=suspended or 0,
            recent_accounts=[
                ReportedAccount(user=people[i], reports=len(rows), last_report_id=rows[0].id, last_at=rows[0].created_at)
                for i, rows in accounts.items()
                if i in people
            ],
            recent_listings=[
                ReportedListing(listing=items[i], reports=len(rows), last_report_id=rows[0].id, last_at=rows[0].created_at)
                for i, rows in listings.items()
                if i in items
            ],
        )

    def _owners(self, reports: Iterable[ReportRecord]) -> dict[int, int | None]:
        ids = {r.listing_id for r in reports if r.listing_id is not None}
        return dict(self._db.execute(select(ListingRecord.id, ListingRecord.owner_id).where(ListingRecord.id.in_(ids))).all())

    def _counts(self) -> dict[str, int]:
        counts = dict.fromkeys(STATUSES, 0)
        for name, n in self._db.execute(select(ReportRecord.status, func.count()).group_by(ReportRecord.status)):
            counts["submitted" if name == "received" else name] += n
        return counts

    def page(
        self,
        *,
        status: str | None,
        before_id: int | None,
        limit: int,
        target: str | None = None,
        reason: str | None = None,
        text: str = "",
    ) -> AdminReportPage:
        query = select(ReportRecord)
        if target is not None:
            query = query.where(ReportRecord.target == target)
        if reason is not None:
            query = query.where(ReportRecord.reason == reason)
        for word in text.split()[:5]:
            query = query.where(_mentions(word))
        if status is not None:
            query = query.where(ReportRecord.status.in_(_stored(status)))
        if before_id is not None:
            query = query.where(ReportRecord.id < before_id)
        rows = list(self._db.scalars(query.order_by(ReportRecord.id.desc()).limit(limit)))
        return AdminReportPage(items=self._views(rows), counts=self._counts())

    def _views(self, rows: list[ReportRecord]) -> list[AdminReport]:
        listings = self._listings.by_ids([r.listing_id for r in rows if r.listing_id is not None])
        owners = self._owners(rows)
        subjects = {r.id: r.user_id or owners.get(r.listing_id or 0) for r in rows}
        people = self._users.public_users([*(r.reporter_id for r in rows), *(i for i in subjects.values() if i)])
        return [
            AdminReport(
                **ReportRead.model_validate(r).model_dump(),
                reporter=people[r.reporter_id],
                subject=people.get(subjects[r.id] or 0),
                listing=listings.get(r.listing_id or 0),
            )
            for r in rows
        ]

    def _subject_id(self, report: ReportRecord) -> int | None:
        if report.user_id is not None:
            return report.user_id
        listing = self._db.get(ListingRecord, report.listing_id) if report.listing_id else None
        return listing.owner_id if listing else None

    def read(self, report_id: int) -> AdminReportDetail:
        report = self._report(report_id)
        subject_id = self._subject_id(report)
        concerned = [ModerationActionRecord.report_id == report.id]
        if subject_id is not None:
            concerned.append(ModerationActionRecord.user_id == subject_id)
        actions = list(self._db.scalars(select(ModerationActionRecord).where(or_(*concerned))))
        return AdminReportDetail(
            **self._views([report])[0].model_dump(),
            account=self._account(subject_id) if subject_id is not None else None,
            evidence=report.evidence,
            actions=self._log(actions),
        )

    def _log(self, actions: list[ModerationActionRecord]) -> list[ActionRead]:
        ids = {i for a in actions for i in (a.moderator_id, a.user_id) if i is not None}
        names = {u.id: u.display_name for u in UserRepository(self._db).by_ids(ids)}
        titles = dict(
            self._db.execute(
                select(ListingRecord.id, ListingRecord.title).where(ListingRecord.id.in_({a.listing_id for a in actions}))
            ).all()
        )
        return [
            ActionRead.model_validate(a).model_copy(
                update={
                    "moderator_name": names.get(a.moderator_id, ""),
                    "user_name": names.get(a.user_id, ""),
                    "listing_title": titles.get(a.listing_id, ""),
                }
            )
            for a in actions
        ]

    def history(
        self, *, before_id: int | None, limit: int, user_id: int | None = None, action: str | None = None
    ) -> ActionPage:
        """The audit log, newest first."""
        query = select(ModerationActionRecord)
        if before_id is not None:
            query = query.where(ModerationActionRecord.id < before_id)
        if user_id is not None:
            query = query.where(ModerationActionRecord.user_id == user_id)
        if action is not None:
            query = query.where(ModerationActionRecord.action == action)
        rows = self._db.scalars(query.order_by(ModerationActionRecord.id.desc()).limit(limit))
        return ActionPage(items=self._log(list(rows)))

    def _report(self, report_id: int) -> ReportRecord:
        report = self._db.get(ReportRecord, report_id)
        if report is None:
            raise not_found("Report")
        return report

    def _account(self, user_id: int) -> AccountState | None:
        user = self._db.get(UserRecord, user_id)
        if user is None:
            return None
        own = select(ListingRecord.id).where(ListingRecord.owner_id == user_id)
        reporters = self._db.scalar(
            select(func.count(func.distinct(ReportRecord.reporter_id))).where(
                or_(ReportRecord.user_id == user_id, ReportRecord.listing_id.in_(own))
            )
        )
        suspended = user.is_suspended()
        return AccountState(
            user=self._users.public_users([user_id])[user_id],
            email_verified=user.email_verified_at is not None,
            closed=user.deleted_at is not None,
            restricted_until=user.restricted_until if user.is_restricted() else None,
            suspended=suspended,
            suspended_until=user.suspended_until if suspended else None,
            active_listing_count=UserRepository(self._db).listing_count(user_id, ("active", "reserved")),
            reports_received=reporters or 0,
        )

    # ---- Deciding ----
    def decide(self, moderator: UserRecord, report_id: int, decision: Decision) -> AdminReportDetail:
        """The decision, its consequences and its record: all or nothing."""
        report = self._db.scalars(
            select(ReportRecord)
            .where(ReportRecord.id == report_id)
            .with_for_update(key_share=True)
            .execution_options(populate_existing=True)
        ).one_or_none()
        if report is None:
            raise not_found("Report")
        if decision.action in OWNER_ONLY:
            self._require_owner(moderator)
        subject_id = self._subject_id(report)
        until = utcnow() + timedelta(days=decision.days) if decision.action in ("restrict", "suspend") and decision.days else None
        before = ReportRead.model_validate(report).status
        after = _AFTER.get(decision.action, before)
        # What it changes comes first: the record says it, and is written once.
        user, listing = None, None
        changed = (before, after)
        if decision.action in _ON_ACCOUNT:
            user = self._subject(moderator, subject_id)
            changed = self._act_on_account(user, decision.action, until)
        elif decision.action == "remove_listing":
            listing = self._db.get(ListingRecord, report.listing_id) if report.listing_id else None
            if listing is None:
                raise invalid("no_listing", "This report is not about a listing.")
            user = self._db.get(UserRecord, listing.owner_id) if listing.owner_id else None
            changed = self._remove_listing(listing, user or moderator)
        record = ModerationActionRecord(
            moderator_id=moderator.id,
            report_id=report.id,
            user_id=subject_id,
            listing_id=report.listing_id,
            action=decision.action,
            reason=(decision.reason or _RULE_OF.get(report.reason, "other")) if decision.action in _TOLD_WHY else "",
            note=decision.note,
            until=until,
            previous_status=changed[0],
            new_status=changed[1],
        )
        self._db.add(record)
        self._db.flush()  # the person concerned is told its number
        if user is not None and user.deleted_at is None and not (listing is not None and changed[0] == changed[1]):
            self._tell(user, _TOLD_AS[decision.action], record, listing=listing)
        report.status = after
        report.updated_at = utcnow()
        if after != before and after in ("resolved", "dismissed"):
            # Same text either way: the reporter learns that it was looked
            # into, not what was decided about somebody else.
            self._notifications.notify(report.reporter_id, "report_updated")
        self._finish()
        return self.read(report_id)

    def _finish(self) -> None:
        self._db.commit()
        for to, letter in self._letters:
            if self._mail is not None:
                self._mail(to, letter)
        self._letters.clear()

    def _require_owner(self, moderator: UserRecord) -> None:
        if self._users.role(moderator) != "owner":
            raise forbidden("owner_only", "Only the owner can do this.")

    def _subject(self, moderator: UserRecord, user_id: int | None) -> UserRecord:
        user = self._db.get(UserRecord, user_id) if user_id is not None else None
        if user is None or user.deleted_at is not None:
            raise conflict("account_closed", "This account is closed.")
        role = self._users.role(user)
        if user.id == moderator.id or role == "owner" or (role == "moderator" and self._users.role(moderator) != "owner"):
            raise forbidden("not_on_moderators", "Moderators cannot act on each other or on themselves.")
        return user

    def _tell(self, user: UserRecord, kind: str, record: ModerationActionRecord, *, listing=None, answer: str = "") -> None:
        """In the app, and by email when the server can send some: a suspended
        person cannot open the app."""
        until = {"until": iso(record.until)} if record.until else {}
        self._notifications.notify(user.id, kind, listing=listing, action_id=record.id, reason=record.reason, **until)
        if user.email and user.email_verified_at is not None:
            letter = notice_email(
                kind,
                user.language,
                reason=record.reason,
                days=APPEAL_DAYS,
                title=listing.title if listing else "",
                until=as_utc(record.until).strftime("%d/%m/%Y") if record.until else "",
                answer=answer,
            )
            self._letters.append((user.email, letter))

    def _act_on_account(self, user: UserRecord, action: str, until: datetime | None) -> tuple[str, str]:
        before = _state(user)
        if action == "restrict":
            user.restricted_until = until
        elif action in ("suspend", "disable"):
            user.suspended_at = utcnow()
            user.suspended_until = until
            self._db.flush()
            AccountService(self._db).suspend(user)
        elif action == "reinstate":
            user.restricted_until = user.suspended_at = user.suspended_until = None
        return before, _state(user)

    def _remove_listing(self, listing: ListingRecord, owner: UserRecord) -> tuple[str, str]:
        before = listing.status
        if before != "removed":
            # Deals are ended in the owner's name: the moderator stays out of sight.
            AccountService(self._db).take_down(listing.id, owner)
        return before, "removed"

    # ---- Appeals ----
    def _appeal_counts(self) -> dict[str, int]:
        counts = dict.fromkeys(APPEAL_STATUSES, 0)
        counts.update(self._db.execute(select(AppealRecord.status, func.count()).group_by(AppealRecord.status)).all())
        return counts

    def appeals(self, *, status: str | None, before_id: int | None, limit: int) -> AdminAppealPage:
        query = select(AppealRecord)
        if status is not None:
            query = query.where(AppealRecord.status == status)
        if before_id is not None:
            query = query.where(AppealRecord.id < before_id)
        rows = list(self._db.scalars(query.order_by(AppealRecord.id.desc()).limit(limit)))
        return AdminAppealPage(items=self._appeal_views(rows), counts=self._appeal_counts())

    def _appeal_views(self, rows: list[AppealRecord]) -> list[AdminAppeal]:
        people = self._users.public_users(r.user_id for r in rows)
        actions = self._db.scalars(
            select(ModerationActionRecord).where(ModerationActionRecord.id.in_([r.action_id for r in rows]))
        )
        log = {a.id: a for a in self._log(list(actions))}
        return [
            AdminAppeal(
                **AppealRead.model_validate(r).model_dump(),
                user=people[r.user_id],
                account=self._account(r.user_id),
                decision=log[r.action_id],
            )
            for r in rows
        ]

    def appeal(self, appeal_id: int) -> AdminAppeal:
        row = self._db.get(AppealRecord, appeal_id)
        if row is None:
            raise not_found("Appeal")
        return self._appeal_views([row])[0]

    def answer_appeal(self, owner: UserRecord, appeal_id: int, data: AppealDecision) -> AdminAppeal:
        self._require_owner(owner)
        row = self._db.scalars(
            select(AppealRecord)
            .where(AppealRecord.id == appeal_id)
            .with_for_update(key_share=True)
            .execution_options(populate_existing=True)
        ).one_or_none()
        if row is None:
            raise not_found("Appeal")
        if row.status in ("accepted", "rejected"):
            if row.status == {"accept": "accepted", "reject": "rejected"}.get(data.action):
                return self.appeal(appeal_id)
            raise conflict("appeal_closed", "This appeal was already answered.")
        if data.action == "review":
            row.status = "under_review"
            self._db.commit()
            return self.appeal(appeal_id)
        decision = self._db.get(ModerationActionRecord, row.action_id)
        user = self._db.get(UserRecord, row.user_id)
        assert decision is not None and user is not None
        accepted = data.action == "accept"
        before = row.status
        action, changed = self._take_back(decision, user) if accepted else ("reject_appeal", (before, "rejected"))
        record = ModerationActionRecord(
            moderator_id=owner.id,
            report_id=decision.report_id,
            appeal_id=row.id,
            user_id=user.id,
            listing_id=decision.listing_id,
            action=action,
            reason=decision.reason,
            note=data.note,
            previous_status=changed[0],
            new_status=changed[1],
        )
        self._db.add(record)
        self._db.flush()
        row.status = "accepted" if accepted else "rejected"
        row.answer = data.answer
        row.decided_at = utcnow()
        if user.deleted_at is None:
            listing = self._db.get(ListingRecord, decision.listing_id) if action == "restore_listing" else None
            self._tell(user, f"appeal_{row.status}", record, answer=data.answer, listing=listing)
        self._finish()
        return self.appeal(appeal_id)

    def _take_back(self, decision: ModerationActionRecord, user: UserRecord) -> tuple[str, tuple[str, str]]:
        """Undoes one decision, and only that one: a later decision about the
        same account stays."""
        if decision.action == "remove_listing":
            return "restore_listing", self._restore_listing(decision, user)
        before = _state(user)
        if user.deleted_at is None and decision.action in ("restrict", "suspend", "disable"):
            kinds = ("restrict",) if decision.action == "restrict" else ("suspend", "disable")
            newest = self._db.scalar(
                select(func.max(ModerationActionRecord.id)).where(
                    ModerationActionRecord.user_id == user.id, ModerationActionRecord.action.in_(kinds)
                )
            )
            if newest == decision.id and decision.action == "restrict":
                user.restricted_until = None
            elif newest == decision.id:
                user.suspended_at = user.suspended_until = None
        return "accept_appeal" if decision.action == "warn" else "reinstate", (before, _state(user))

    def _restore_listing(self, decision: ModerationActionRecord, user: UserRecord) -> tuple[str, str]:
        listing = ListingRepository(self._db).lock(decision.listing_id or 0)
        if listing is None or listing.status != "removed" or decision.previous_status == "removed" or user.deleted_at:
            return ("removed", "removed") if listing is None else (listing.status, listing.status)
        UploadRegistry(self._db).claim(list(listing.image_refs), user.id)
        listing.status = StockService(self._db).of([listing])[listing.id].status
        return "removed", listing.status


def _state(user: UserRecord) -> str:
    if user.is_suspended():
        return "suspended" if user.suspended_until else "disabled"
    return "restricted" if user.is_restricted() else "active"


def _mentions(word: str):
    """Reports about, or by, somebody or something called like this."""

    def called(column):
        return column.icontains(word, autoescape=True)

    people = select(UserRecord.id).where(or_(called(UserRecord.display_name), called(UserRecord.username)))
    listings = select(ListingRecord.id).where(or_(called(ListingRecord.title), ListingRecord.owner_id.in_(people)))
    found = [
        called(ReportRecord.details),
        ReportRecord.reporter_id.in_(people),
        ReportRecord.user_id.in_(people),
        ReportRecord.listing_id.in_(listings),
    ]
    if word.lstrip("#").isdigit() and len(word) < 10:
        found.append(ReportRecord.id == int(word.lstrip("#")))
    return or_(*found)


def _stored(status: str) -> tuple[str, ...]:
    return ("submitted", "received") if status == "submitted" else (status,)
