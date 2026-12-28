"""Checks a Google ID token on the server.

The app's word is never enough: the token's signature (Google's public keys),
its audience (our client id), its issuer and its expiry are all verified by
Google's own library before anything in it is believed.
"""

import logging
from dataclasses import dataclass
from typing import Protocol

from app.core.errors import ApiError

logger = logging.getLogger("iterra.google")


@dataclass(frozen=True)
class GoogleIdentity:
    sub: str  # never changes, unlike the address
    email: str
    name: str
    # Google itself runs this mailbox (Gmail, or a company on Google
    # Workspace): the person certainly owns the address today. For any other
    # address Google only remembers that it was verified once.
    authoritative: bool


class GoogleVerifier(Protocol):
    def verify(self, id_token: str) -> GoogleIdentity: ...


class GoogleTokenVerifier:
    def __init__(self, client_ids: list[str], request=None) -> None:
        self._client_ids = client_ids
        self._request = request

    def verify(self, id_token: str) -> GoogleIdentity:
        from google.auth import exceptions
        from google.oauth2 import id_token as google_id_token

        if self._request is None:
            import urllib3
            from google.auth.transport.urllib3 import Request

            self._request = Request(urllib3.PoolManager(timeout=10))
        try:
            claims = google_id_token.verify_oauth2_token(
                id_token, self._request, audience=self._client_ids, clock_skew_in_seconds=10
            )
        except exceptions.TransportError:
            logger.warning("Google's keys could not be fetched.")
            raise ApiError(503, "google_unavailable", "Google cannot be reached. Try again later.") from None
        except (ValueError, exceptions.GoogleAuthError):
            raise ApiError(401, "google_token_invalid", "This Google sign-in is not valid.") from None
        email = str(claims.get("email", "")).strip().lower()
        if not email or claims.get("email_verified") is not True:
            raise ApiError(401, "google_email_unverified", "Google has not verified this address.")
        return GoogleIdentity(
            sub=str(claims["sub"]),
            email=email,
            name=str(claims.get("name", "")),
            authoritative=email.endswith("@gmail.com") or bool(claims.get("hd")),
        )
