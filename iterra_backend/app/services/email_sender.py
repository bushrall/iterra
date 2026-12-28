"""Sends the few emails of the app: verification and password reset codes.

Render's free plan blocks the SMTP ports, so the default provider is an HTTPS
API (Brevo). SMTP is there for servers that allow it. Without configuration
there is no sender at all: the features that need email say so, they never
pretend.
"""

import json
import logging
import smtplib
import ssl
from email.message import EmailMessage
from email.utils import formataddr
from typing import Protocol

import urllib3

from app.core.config import Settings

logger = logging.getLogger("iterra.email")

BREVO_URL = "https://api.brevo.com/v3/smtp/email"
TIMEOUT = 15


class EmailNotSent(Exception):
    """The provider refused or could not be reached. The message holds
    neither the recipient nor the content."""


class EmailSender(Protocol):
    def send(self, to: str, *, subject: str, text: str, html: str) -> None: ...


class BrevoEmailSender:
    def __init__(self, settings: Settings, *, url: str = BREVO_URL) -> None:
        self._url = url
        self._key = settings.brevo_api_key.get_secret_value().strip()
        self._sender = {"name": settings.email_from_name, "email": settings.email_from.strip()}
        self._http = urllib3.PoolManager(retries=False)

    def send(self, to: str, *, subject: str, text: str, html: str) -> None:
        body = {
            "sender": self._sender,
            "to": [{"email": to}],
            "subject": subject,
            "textContent": text,
            "htmlContent": html,
        }
        try:
            answer = self._http.request(
                "POST",
                self._url,
                body=json.dumps(body).encode("utf-8"),
                headers={"api-key": self._key, "content-type": "application/json", "accept": "application/json"},
                timeout=TIMEOUT,
            )
        except urllib3.exceptions.HTTPError as exc:
            raise EmailNotSent(f"Brevo could not be reached ({type(exc).__name__}).") from None
        if answer.status >= 300:
            raise EmailNotSent(f"Brevo refused the email (HTTP {answer.status}, {_code(answer.data)}).")


def _code(data: bytes) -> str:
    """Brevo's error code ("unauthorized", ...), never its message, which may
    repeat the address."""
    try:
        return str(json.loads(data).get("code", "no code"))[:40]
    except (ValueError, AttributeError):
        return "no code"


class SmtpEmailSender:
    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    def send(self, to: str, *, subject: str, text: str, html: str) -> None:
        s = self._settings
        message = EmailMessage()
        message["From"] = formataddr((s.email_from_name, s.email_from.strip()))
        message["To"] = to
        message["Subject"] = subject
        message.set_content(text)
        message.add_alternative(html, subtype="html")
        context = ssl.create_default_context()
        try:
            if s.smtp_port == 465:
                server = smtplib.SMTP_SSL(s.smtp_host, s.smtp_port, timeout=TIMEOUT, context=context)
            else:
                server = smtplib.SMTP(s.smtp_host, s.smtp_port, timeout=TIMEOUT)
            with server:
                if s.smtp_port != 465:
                    server.starttls(context=context)
                if s.smtp_username:
                    server.login(s.smtp_username, s.smtp_password.get_secret_value())
                server.send_message(message)
        except (OSError, smtplib.SMTPException) as exc:
            raise EmailNotSent(f"The SMTP server did not take the email ({type(exc).__name__}).") from None


def create_email_sender(settings: Settings) -> EmailSender | None:
    if not settings.email_configured:
        return None
    return BrevoEmailSender(settings) if settings.email_provider == "brevo" else SmtpEmailSender(settings)
