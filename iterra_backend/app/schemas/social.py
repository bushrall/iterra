"""Schemas of reports."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.schemas.common import RequestModel, UtcDateTime


class ReportCreate(RequestModel):
    target: Literal["listing", "person", "handover"]
    reason: str = Field(min_length=1, max_length=32)
    listing_id: int | None = None
    user_id: int | None = None
    details: str = Field(default="", max_length=1000)

    @model_validator(mode="after")
    def _names_something(self) -> "ReportCreate":
        if self.listing_id is None and self.user_id is None:
            raise ValueError("say which listing or person the report is about")
        return self


class ReportRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    target: str
    reason: str
    listing_id: int | None
    user_id: int | None
    details: str
    status: str
    created_at: UtcDateTime
