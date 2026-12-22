"""The background worker: expiry, push delivery with retries, clean-up."""

import json
import sqlite3
import time
from datetime import datetime, timezone

import pytest
from sqlalchemy.orm import sessionmaker

from app.core.config import Settings
from app.core.clock import utcnow
from app.database import create_db_engine
from app.models.social import UploadRecord
from app.services.image_storage import ImageStorageError
from app.services.push_queue import RETRY_DELAYS, quiet_until
from app.services.push_sender import FcmPushSender, PushResult, create_push_sender
from app.services.push_texts import TEXTS, push_text
from app.services.notification_service import CHANNELS
from app.services.worker import Worker
from tests.conftest import make_client
from tests.people import Person, make_due


class FakeSender:
    """Records what would be pushed; answers with the prepared results."""

    def __init__(self) -> None:
        self.sent: list[tuple[str, str, str, dict]] = []
        self.results: list[PushResult] = []

    def send(self, token, *, title, body, data):
        self.sent.append((token, title, body, data))
        return self.results.pop(0) if self.results else PushResult.SENT


class FakeStorage:
    def __init__(self) -> None:
        self.deleted: list[str] = []
        self.broken = False

    def upload(self, data, *, public_id):
        raise AssertionError("not used here")

    def delete(self, public_id):
        if self.broken:
            raise ImageStorageError("down")
        self.deleted.append(public_id)


@pytest.fixture
def server(db_path):
    with make_client(db_path) as c:
        yield c


@pytest.fixture
def sessions(db_path):
    engine = create_db_engine(f"sqlite:///{db_path}")
    yield sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)
    engine.dispose()


@pytest.fixture
def sender():
    return FakeSender()


@pytest.fixture
def storage():
    return FakeStorage()


@pytest.fixture
def worker(sessions, sender, storage):
    settings = Settings(_env_file=None, worker_interval_seconds=0.2)
    return Worker(sessions, settings, sender=sender, storage=lambda: storage)


@pytest.fixture
def people(server, valid_listing):
    seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
    item = seller.publish(valid_listing)
    return seller, buyer, item, buyer.open_chat(item["id"])


def phone(person, token):
    person.ok("PUT", "/me/devices", {"token": token})


def push_rows(db_path):
    with sqlite3.connect(db_path) as con:
        return con.execute("SELECT push_status, push_attempts FROM notifications ORDER BY id").fetchall()


def make_retry_due(db_path):
    with sqlite3.connect(db_path) as con:
        con.execute("UPDATE notifications SET push_next_at = '2020-01-01 00:00:00'")


# ---- Push ----
def test_an_event_is_pushed_once_to_the_right_phone_in_its_language(people, worker, sender):
    seller, buyer, item, chat = people
    phone(seller, "token-of-amel")
    phone(buyer, "token-of-bilal")
    seller.ok("PATCH", "/me", {"language": "fr"})
    buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 4000})
    worker.run_once()
    worker.run_once()
    ((token, title, body, data),) = sender.sent
    assert token == "token-of-amel"
    assert title == "Nouvelle offre : 4\u202f000 DZD" and body == "Bilal a fait une offre pour Wool coat, camel"
    assert data["kind"] == "offer_received" and data["conversation_id"] == str(chat)


def test_the_text_of_a_message_is_not_pushed(people, worker, sender):
    seller, buyer, _, chat = people
    phone(seller, "token-of-amel")
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "My address is 5 rue X"})
    worker.run_once()
    assert len(sender.sent) == 1 and "rue X" not in str(sender.sent)


def test_a_failed_push_is_tried_again_and_then_given_up(people, worker, sender, db_path):
    seller, buyer, _, chat = people
    phone(seller, "token-of-amel")
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    sender.results = [PushResult.RETRY]
    worker.run_once()
    assert push_rows(db_path) == [("pending", 1)]
    worker.run_once()  # not due yet
    assert len(sender.sent) == 1
    make_retry_due(db_path)
    worker.run_once()
    assert push_rows(db_path) == [("sent", 1)]

    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi again"})
    sender.results = [PushResult.RETRY] * 20
    for _ in range(len(RETRY_DELAYS) + 3):
        make_retry_due(db_path)
        worker.run_once()
    assert push_rows(db_path)[-1] == ("failed", len(RETRY_DELAYS) + 1)


def test_a_token_google_forgot_is_removed(people, worker, sender, db_path):
    seller, buyer, _, chat = people
    phone(seller, "token-of-amel")
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    sender.results = [PushResult.UNREGISTERED]
    worker.run_once()
    with sqlite3.connect(db_path) as con:
        assert con.execute("SELECT count(*) FROM device_tokens").fetchone() == (0,)


def test_signing_out_stops_the_pushes_of_that_phone(people, worker, sender):
    seller, buyer, _, chat = people
    phone(seller, "token-of-amel")
    seller.ok("POST", "/auth/logout")
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    worker.run_once()
    assert sender.sent == []


def test_a_phone_belongs_to_the_last_account_signed_in(people, worker, sender):
    seller, buyer, _, chat = people
    phone(seller, "the-same-phone")
    phone(buyer, "the-same-phone")
    buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
    worker.run_once()
    assert sender.sent == []


def test_muted_channels_are_not_pushed_but_still_listed(people, worker, sender):
    seller, buyer, _, chat = people
    phone(seller, "token-of-amel")
    seller.ok("PATCH", "/me", {"muted_channels": ["offers"]})
    buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 4000})
    worker.run_once()
    assert sender.sent == [] and seller.notifications() == ["offer_received"]


def test_quiet_hours_are_algerian_nights():
    def at(day, hour, minute=0):
        return datetime(2026, 12, day, hour, minute, tzinfo=timezone.utc)

    assert quiet_until(at(21, 20, 59)) is None  # 21:59 in Algiers
    assert quiet_until(at(21, 21)) == at(22, 7)  # 22:00 -> 08:00 the next day
    assert quiet_until(at(22, 3)) == at(22, 7)
    assert quiet_until(at(22, 7)) is None


def test_every_kind_has_a_text_in_the_three_languages():
    assert set(TEXTS) == set(CHANNELS)
    for kind, texts in TEXTS.items():
        assert set(texts) == {"en", "fr", "ar"}, kind
        for language in texts:
            title, body = push_text(kind, language, {"name": "N{title}", "title": "T", "amount": 1000})
            assert title and body and "{amount}" not in title + body


def test_reading_notifications(people):
    seller, buyer, _, chat = people
    buyer.ok("POST", f"/conversations/{chat}/offers", {"amount": 4000})
    buyer.ok("POST", f"/conversations/{chat}/reservation")
    page = seller.ok("GET", "/me/notifications")
    assert page["unread_count"] == 2
    buyer.ok("POST", "/me/notifications/read", {"ids": [page["items"][0]["id"]]})  # not Bilal's
    assert seller.ok("GET", "/me/notifications")["unread_count"] == 2
    seller.ok("POST", "/me/notifications/read", {"ids": [page["items"][0]["id"]]})
    assert seller.ok("GET", "/me/notifications")["unread_count"] == 1
    seller.ok("POST", "/me/notifications/read", {})
    assert seller.ok("GET", "/me/notifications")["unread_count"] == 0


# ---- Firebase ----
def test_answers_of_firebase_are_understood():
    def error(code):
        return json.dumps({"error": {"details": [{"errorCode": code}]}}).encode()

    read = FcmPushSender._read
    assert read(200, b"{}") is PushResult.SENT
    assert read(404, error("UNREGISTERED")) is PushResult.UNREGISTERED
    assert read(403, error("SENDER_ID_MISMATCH")) is PushResult.UNREGISTERED
    assert read(429, error("QUOTA_EXCEEDED")) is PushResult.RETRY
    assert read(503, b"<html>") is PushResult.RETRY
    assert read(400, error("INVALID_ARGUMENT")) is PushResult.REJECTED


def test_push_is_off_without_or_with_an_unusable_key(caplog, tmp_path):
    assert create_push_sender(Settings(_env_file=None)) is None
    bad = Settings(_env_file=None, firebase_service_account_json='{"private_key": "TOP-SECRET", ')
    assert create_push_sender(bad) is None
    missing = Settings(_env_file=None, firebase_service_account_file=str(tmp_path / "none.json"))
    assert create_push_sender(missing) is None
    assert "TOP-SECRET" not in caplog.text


def test_a_service_account_is_accepted():
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import rsa

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048).private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    )
    account = {
        "type": "service_account", "project_id": "demo", "private_key": key.decode(),
        "client_email": "push@demo.example.test", "token_uri": "https://oauth2.googleapis.com/token",
    }  # fmt: skip
    settings = Settings(_env_file=None, firebase_service_account_json=json.dumps(account))
    assert create_push_sender(settings)._url == "https://fcm.googleapis.com/v1/projects/demo/messages:send"


# ---- Expiry without anybody looking ----
def test_the_worker_releases_expired_reservations(people, server, worker, sessions, db_path):
    seller, buyer, item, chat = people
    reservation = buyer.ok("POST", f"/conversations/{chat}/reservation")["conversation"]["reservations"][0]
    make_due(sessions.kw["bind"], "reservations", reservation["id"])
    worker.run_once()
    worker.run_once()
    assert server.get(f"/listings/{item['id']}").json()["status"] == "active"
    assert seller.notifications().count("reservation_expired") == buyer.notifications().count("reservation_expired") == 1


def test_the_running_worker_reacts_to_a_new_notification(db_path, valid_listing, sender):
    """The real thread, started and stopped like in production."""
    with make_client(db_path) as server:
        engine = create_db_engine(f"sqlite:///{db_path}")
        sessions = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)
        worker = Worker(sessions, Settings(_env_file=None, worker_interval_seconds=0.2), sender=sender)
        worker.start()
        try:
            seller, buyer = Person(server, "Amel"), Person(server, "Bilal")
            phone(seller, "token-of-amel")
            chat = buyer.open_chat(seller.publish(valid_listing)["id"])
            buyer.ok("POST", f"/conversations/{chat}/messages", {"text": "Hi"})
            deadline = time.monotonic() + 5
            while not sender.sent and time.monotonic() < deadline:
                time.sleep(0.05)
        finally:
            worker.stop()
            engine.dispose()
    assert len(sender.sent) == 1
    assert not worker._thread.is_alive()


# ---- Clean-up ----
def add_upload(sessions, owner_id, name, *, old):
    url = f"https://res.cloudinary.com/demo/image/upload/v1/{name}.jpg"
    since = datetime(2020, 1, 1, tzinfo=timezone.utc) if old else utcnow()
    with sessions() as db:
        db.add(UploadRecord(public_id=name, secure_url=url, owner_id=owner_id, unused_since=since))
        db.commit()
    return url


def test_photos_nobody_uses_are_deleted_after_a_while(people, worker, storage, sessions, valid_listing):
    seller, buyer, _, _ = people
    gone = add_upload(sessions, seller.id, "abandoned", old=True)
    add_upload(sessions, seller.id, "just-sent", old=False)
    used = add_upload(sessions, seller.id, "in-use", old=False)
    seller.publish(valid_listing, image_refs=[used], photo_count=1)
    # Marked unused by mistake, but a listing shows it: it must survive.
    with sessions() as db:
        db.get(UploadRecord, "in-use").unused_since = datetime(2020, 1, 1, tzinfo=timezone.utc)
        db.commit()
    worker.run_once()
    assert storage.deleted == ["abandoned"]
    # An old draft that still points to it gets a clear answer.
    answer = seller.post("/listings", {**valid_listing, "image_refs": [gone], "photo_count": 1})
    assert (answer.status_code, answer.json()["code"]) == (409, "photo_expired")


def test_a_failed_deletion_is_tried_again(people, worker, storage, sessions):
    add_upload(sessions, people[0].id, "abandoned", old=True)
    storage.broken = True
    worker.run_once()
    storage.broken = False
    worker._last_cleanup = None
    worker.run_once()
    assert storage.deleted == ["abandoned"]


def test_somebody_elses_photo_cannot_be_used(people, sessions, valid_listing):
    seller, buyer, _, chat = people
    url = add_upload(sessions, seller.id, "private-photo", old=False)
    answers = [
        buyer.post("/listings", {**valid_listing, "image_refs": [url], "photo_count": 1}),
        buyer.call("PATCH", "/me", json={"avatar_url": url}),
        buyer.post(f"/conversations/{chat}/messages", {"image_url": url}),
    ]
    assert [(a.status_code, a.json()["code"]) for a in answers] == [(422, "invalid_photo")] * 3
    seller.ok("PATCH", "/me", {"avatar_url": url})
    assert seller.ok("PATCH", "/me", {"avatar_url": ""})["avatar_url"] is None
