"""Schemas of reports."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.schemas.common import RequestModel, UtcDateTime

PERSON_REASONS = ("fraud", "harassment", "impersonation", "spam", "deceptive", "inappropriate", "other")
LISTING_REASONS = ("misleading", "prohibited", "suspicious_seller", "incorrect_info", "spam_duplicate", "other")
# Sent by apps installed before the lists above existed.
_OLD_REASONS = ("not_as_described", "scam", "prohibited_item", "offensive", "duplicate", "other")

ReportStatus = Literal["submitted", "under_review", "action_required", "resolved", "dismissed"]


class ReportCreate(RequestModel):
    target: Literal["listing", "person", "handover"]
    reason: str = Field(description=f"A person: {', '.join(PERSON_REASONS)}. A listing: {', '.join(LISTING_REASONS)}.")
    listing_id: int | None = None
    user_id: int | None = None
    # The conversation the report comes from; the moderators then see its
    # latest messages. Only a participant can name it.
    conversation_id: int | None = None
    details: str = Field(default="", max_length=1000)

    @model_validator(mode="after")
    def _is_complete(self) -> "ReportCreate":
        if self.listing_id is None and self.user_id is None:
            raise ValueError("say which listing or person the report is about")
        if self.target == "listing" and self.listing_id is None:
            raise ValueError("say which listing the report is about")
        if self.target == "person" and self.user_id is None:
            raise ValueError("say which person the report is about")
        known = {"listing": LISTING_REASONS, "person": PERSON_REASONS}.get(
            self.target, LISTING_REASONS + PERSON_REASONS
        )
        if self.reason not in known and self.reason not in _OLD_REASONS:
            raise ValueError("unknown reason")
        return self


def _status(v: str) -> str:
    # The name used before reports had a workflow.
    return "submitted" if v == "received" else v


class ReportRead(BaseModel):
    """What the reporter sees: where it stands, never what was decided."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    target: str
    reason: str
    listing_id: int | None
    user_id: int | None
    details: str
    status: str
    created_at: UtcDateTime
    updated_at: UtcDateTime | None = None

    _rename = field_validator("status")(_status)


class ReportSent(ReportRead):
    already_reported: bool = Field(default=False, description="An open report of the same thing existed: it is returned.")
