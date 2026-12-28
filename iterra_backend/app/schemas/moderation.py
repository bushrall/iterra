"""Schemas of moderation: the moderators' API, and what a person is told about
decisions that concern them."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.schemas.common import RequestModel, UtcDateTime
from app.schemas.listing import ListingRead
from app.schemas.social import ReportRead, ReportStatus
from app.schemas.user import PublicUser

Action = Literal[
    "review", "flag", "dismiss", "resolve", "warn", "remove_listing", "restrict", "suspend", "disable", "reinstate"
]
# The rule that was broken: chosen by the moderator, told to the person.
ReasonCode = Literal[
    "prohibited", "misleading", "fraud", "harassment", "impersonation", "spam", "inappropriate", "other"
]
AppealStatus = Literal["submitted", "under_review", "accepted", "rejected"]


class Decision(RequestModel):
    """- review, flag, dismiss, resolve: only the state of the report.
    - warn, restrict (`days`), suspend (`days`), disable, reinstate: the account.
    - remove_listing: the reported listing.

    suspend, disable and reinstate are for the owner only."""

    action: Action
    reason: ReasonCode | None = Field(
        default=None, description="Told to the person. Left out: the one that matches the report."
    )
    note: str = Field(default="", max_length=1000, description="For the moderators only.")
    days: int | None = Field(default=None, ge=1, le=365)

    @model_validator(mode="after")
    def _has_a_length(self) -> "Decision":
        if self.action in ("restrict", "suspend") and self.days is None:
            raise ValueError("say for how many days")
        return self


class ActionRead(BaseModel):
    """One line of the audit log."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    moderator_id: int
    moderator_name: str = ""
    report_id: int | None
    appeal_id: int | None = None
    user_id: int | None
    user_name: str = ""
    listing_id: int | None
    listing_title: str = ""
    action: str
    reason: str = ""
    note: str
    previous_status: str = ""
    new_status: str = ""
    until: UtcDateTime | None
    created_at: UtcDateTime


class ActionPage(BaseModel):
    items: list[ActionRead]


class AccountState(BaseModel):
    """The reported person, with what a moderator needs to decide."""

    user: PublicUser
    email_verified: bool
    closed: bool
    restricted_until: UtcDateTime | None
    suspended: bool
    suspended_until: UtcDateTime | None = Field(description="Null while suspended: permanently.")
    active_listing_count: int
    reports_received: int = Field(description="Reports by different people.")


class AdminReport(ReportRead):
    reporter: PublicUser
    subject: PublicUser | None = Field(description="The reported person, or the owner of the reported listing.")
    listing: ListingRead | None


class AdminReportPage(BaseModel):
    items: list[AdminReport]
    counts: dict[ReportStatus, int] = Field(description="Of every report, whatever the filters.")


class AdminReportDetail(AdminReport):
    account: AccountState | None
    evidence: dict | None = Field(description="Copies made when the report was sent.")
    actions: list[ActionRead] = Field(description="Every decision about this person or listing, newest first.")

    @field_validator("actions")
    @classmethod
    def _newest_first(cls, v: list[ActionRead]) -> list[ActionRead]:
        return sorted(v, key=lambda a: a.id, reverse=True)


# ---- Appeals ----
class AppealCreate(RequestModel):
    message: str = Field(min_length=10, max_length=1000)


class AppealRead(BaseModel):
    """What the person who appealed sees."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    action_id: int
    message: str
    status: AppealStatus
    answer: str
    created_at: UtcDateTime
    decided_at: UtcDateTime | None


class NoticeRead(BaseModel):
    """A decision about me, without who took it or who reported it."""

    id: int
    action: Literal["warn", "remove_listing", "restrict", "suspend", "disable", "reinstate", "restore_listing"]
    reason: str
    listing_id: int | None
    listing_title: str | None
    until: UtcDateTime | None
    created_at: UtcDateTime
    appeal: AppealRead | None
    can_appeal: bool


class AdminAppeal(AppealRead):
    user: PublicUser
    account: AccountState | None
    decision: ActionRead = Field(description="The decision it is about.")


class AdminAppealPage(BaseModel):
    items: list[AdminAppeal]
    counts: dict[AppealStatus, int]


class AppealDecision(RequestModel):
    """accept: the decision is taken back. reject: it stays. review: somebody
    is looking at it."""

    action: Literal["review", "accept", "reject"]
    answer: str = Field(default="", max_length=1000, description="Told to the person.")
    note: str = Field(default="", max_length=1000, description="For the moderators only.")


# ---- Dashboard ----
class ReportedAccount(BaseModel):
    user: PublicUser
    reports: int
    last_report_id: int
    last_at: UtcDateTime


class ReportedListing(BaseModel):
    listing: ListingRead
    reports: int
    last_report_id: int
    last_at: UtcDateTime


class Overview(BaseModel):
    reports: dict[ReportStatus, int]
    total_reports: int
    appeals_waiting: int
    outstanding: int = Field(description="Open reports and appeals.")
    restricted_accounts: int
    suspended_accounts: int
    recent_accounts: list[ReportedAccount]
    recent_listings: list[ReportedListing]
