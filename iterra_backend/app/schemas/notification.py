"""Schemas of notifications and devices."""

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import RequestModel, UtcDateTime


class NotificationRead(BaseModel):
    """`kind` and `params` let the app write the text in its own language."""

    model_config = ConfigDict(from_attributes=True)

    id: int
    kind: str
    actor_id: int | None
    listing_id: int | None
    conversation_id: int | None
    handover_id: int | None
    params: dict
    created_at: UtcDateTime
    read_at: UtcDateTime | None


class NotificationPage(BaseModel):
    items: list[NotificationRead]
    unread_count: int


class NotificationsRead(RequestModel):
    ids: list[int] | None = Field(default=None, max_length=200, description="Leave out to mark everything as read.")


class DeviceRegistration(RequestModel):
    token: str = Field(min_length=10, max_length=512, repr=False)
    platform: Literal["android", "ios"] = "android"
