"""Pieces shared by the request and response schemas."""

from datetime import datetime
from typing import Annotated

from pydantic import BaseModel, ConfigDict, PlainSerializer

from app.core.clock import iso

# A stored time, sent as "2026-12-21T18:00:00Z".
UtcDateTime = Annotated[datetime, PlainSerializer(iso, return_type=str)]


class RequestModel(BaseModel):
    """Refuses unknown fields and trims texts."""

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class ErrorBody(BaseModel):
    detail: str
    code: str
