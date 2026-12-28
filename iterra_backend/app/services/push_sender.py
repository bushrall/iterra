"""Sends a push notification through Firebase Cloud Messaging (HTTP v1).

The service account comes from the server's environment. Without it the app
still works: notifications are listed inside the app, they are just not
pushed to a closed phone.
"""

import json
import logging
from enum import Enum
from pathlib import Path
from typing import Protocol

from app.core.config import Settings

logger = logging.getLogger("iterra.push")

_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
# The channel the app creates at start-up (FcmService).
ANDROID_CHANNEL = "iterra_high_importance"


class PushResult(Enum):
    SENT = "sent"
    # Google does not know this phone any more: forget the token.
    UNREGISTERED = "unregistered"
    # Busy or unreachable: worth trying again.
    RETRY = "retry"
    # Refused for a reason that a retry would not change.
    REJECTED = "rejected"


class PushSender(Protocol):
    def send(self, token: str, *, title: str, body: str, data: dict[str, str], tag: str) -> PushResult: ...


class PushNotConfigured(Exception):
    """No usable service account. The message never contains the key."""


class FcmPushSender:
    def __init__(self, account: dict) -> None:
        from google.auth.transport.urllib3 import AuthorizedHttp
        from google.oauth2 import service_account

        try:
            credentials = service_account.Credentials.from_service_account_info(account, scopes=[_SCOPE])
            self._url = f"https://fcm.googleapis.com/v1/projects/{account['project_id']}/messages:send"
        except (KeyError, ValueError):
            raise PushNotConfigured("The Firebase service account is incomplete.") from None
        self._http = AuthorizedHttp(credentials)

    def send(self, token: str, *, title: str, body: str, data: dict[str, str], tag: str) -> PushResult:
        message = {
            "token": token,
            "notification": {"title": title, "body": body},
            "data": data,
            "android": {"priority": "HIGH", "ttl": "86400s", "notification": {"channel_id": ANDROID_CHANNEL, "tag": tag}},
        }
        try:
            response = self._http.request(
                "POST",
                self._url,
                body=json.dumps({"message": message}).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                timeout=15,
                retries=False,
            )
        except Exception as exc:  # network, or Google refused to give an access token
            logger.warning("Push not delivered: %s", type(exc).__name__)
            return PushResult.RETRY
        return self._read(response.status, response.data)

    @staticmethod
    def _read(status: int, body: bytes) -> PushResult:
        if status == 200:
            return PushResult.SENT
        code = ""
        try:
            for detail in json.loads(body)["error"].get("details", []):
                code = detail.get("errorCode", code)
        except (ValueError, KeyError, TypeError, AttributeError):
            pass
        logger.warning("Push refused: HTTP %s %s", status, code)
        if code in ("UNREGISTERED", "SENDER_ID_MISMATCH"):
            return PushResult.UNREGISTERED
        if status == 429 or status >= 500 or status == 401:
            return PushResult.RETRY
        return PushResult.REJECTED


def create_push_sender(settings: Settings) -> PushSender | None:
    """The FCM sender, or None (with one log line) when it is not set up."""
    raw = settings.firebase_service_account_json.get_secret_value().strip()
    path = settings.firebase_service_account_file.strip()
    try:
        if not raw and path:
            raw = Path(path).read_text(encoding="utf-8")
        if not raw:
            logger.warning("Push notifications are off: no Firebase service account is configured.")
            return None
        return FcmPushSender(json.loads(raw))
    except (OSError, ValueError, PushNotConfigured) as exc:
        # Not the exception's text: a JSON error may quote the key.
        logger.error("Push notifications are off: unusable Firebase service account (%s).", type(exc).__name__)
        return None
