"""The real API on 127.0.0.1 for the Flutter end-to-end tests.

Everything is the production code (routers, services, SQL, background worker,
Cloudinary SDK), with a few differences that only exist in this file:

- the database is a new SQLite file, or `--database-url` (E2E_DATABASE_URL), never data/iterra.db;
- photos go to tests/fake_cloudinary.py instead of a Cloudinary account;
- password hashing is cheap, and the sign-in limit is off;
- with `--email`, codes go to a list (`GET /_test/emails`) instead of an email
  provider; Google ID tokens are the JSON of an identity, prefixed with "test:";
- `moderator@example.test` is a moderator, and `owner@example.test` the owner, once `POST /_test/verify` verified it;
- `POST /_test/clock {"hours": 25}` moves the server's clock forward, so an
  expiry can be tested without waiting for a day.

It prints `READY <port>` when it accepts requests::

    python -m tests.app_test_server --port 0
"""

import argparse
import json
import os
import socket
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

CLOUD = {"cloud": "test-cloud", "api_key": "123456789012345", "api_secret": "not-a-real-secret"}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--database-url", default=os.environ.get("E2E_DATABASE_URL"))
    parser.add_argument("--email", action="store_true", help="ask new accounts to verify their address")
    args = parser.parse_args()

    # The clock is replaced before anything imports it.
    from app.core import clock

    shift = [timedelta()]
    clock.utcnow = lambda: datetime.now(timezone.utc) + shift[0]

    from tests.fake_cloudinary import FakeCloudinaryServer

    with tempfile.TemporaryDirectory(prefix="iterra-e2e-") as folder, FakeCloudinaryServer(**CLOUD) as photos:
        os.environ.update(
            {
                "ITERRA_DATABASE_URL": args.database_url or f"sqlite:///{Path(folder) / 'e2e.db'}",
                "ITERRA_AUTO_CREATE_TABLES": "true",
                "ITERRA_CLOUDINARY_CLOUD_NAME": CLOUD["cloud"],
                "ITERRA_CLOUDINARY_API_KEY": CLOUD["api_key"],
                "ITERRA_CLOUDINARY_API_SECRET": CLOUD["api_secret"],
                "ITERRA_AUTH_RATE_LIMIT": "0",
                "ITERRA_UPLOAD_RATE_LIMIT": "0",
                "CLOUDINARY_UPLOAD_PREFIX": photos.url,
                "ITERRA_MODERATOR_EMAILS": "moderator@example.test",
                "ITERRA_OWNER_EMAIL": "owner@example.test",
                "ITERRA_GOOGLE_CLIENT_IDS": "test-client.apps.googleusercontent.com",
                "ITERRA_EMAIL_PROVIDER": "brevo" if args.email else "",
                "ITERRA_EMAIL_FROM": "iterra@example.test",
                "ITERRA_BREVO_API_KEY": "not-a-real-key",
            }
        )
        os.environ.pop("DATABASE_URL", None)

        import cloudinary
        import uvicorn
        from fastapi import Response

        from app.core import security
        from app.main import create_app

        cloudinary.config(upload_prefix=photos.url)
        security._N = 2**4
        app = create_app()

        from app.database import SessionLocal
        from app.models.user import UserRecord
        from app.routers.auth import get_email_sender, get_google_verifier
        from app.services.google_identity import GoogleIdentity

        emails: list[dict] = []

        class ListedEmails:
            def send(self, to: str, *, subject: str, text: str, html: str) -> None:
                emails.append({"to": to, "subject": subject, "text": text})

        class TestIdentities:
            def verify(self, id_token: str) -> GoogleIdentity:
                return GoogleIdentity(**json.loads(id_token.removeprefix("test:")))

        app.dependency_overrides[get_google_verifier] = TestIdentities
        if args.email:
            app.dependency_overrides[get_email_sender] = ListedEmails

        @app.get("/_test/emails")
        def sent_emails() -> list[dict]:
            return emails

        @app.post("/_test/verify")
        def verify(body: dict[str, str]) -> dict:
            with SessionLocal() as db:
                user = db.query(UserRecord).filter_by(email=body["email"]).one()
                user.email_verified_at = clock.utcnow()
                db.commit()
            return {}

        @app.post("/_test/clock")
        def move_clock(body: dict[str, float]) -> dict:
            shift[0] += timedelta(hours=body.get("hours", 0), minutes=body.get("minutes", 0))
            return {"now": clock.utcnow().isoformat()}

        @app.post("/_test/photos/fail")
        def lose_next_answer() -> dict:
            photos.state.lose_next_upload_answer = True
            return {}

        @app.get("/_test/photo")
        def photo(url: str) -> Response:
            """What Cloudinary would deliver for `url` (whatever its size options)."""
            for asset in photos.state.assets.values():
                if asset.public_id in url:
                    return Response(asset.data, media_type="image/jpeg")
            return Response(status_code=404)

        listener = socket.create_server(("127.0.0.1", args.port))
        print(f"READY {listener.getsockname()[1]}", flush=True)
        uvicorn.Server(uvicorn.Config(app, log_level="warning")).run(sockets=[listener])


if __name__ == "__main__":
    main()
