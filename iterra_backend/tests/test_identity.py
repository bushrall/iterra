"""Email verification, forgotten passwords, Google sign-in."""

import json
import re
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

import pytest
from sqlalchemy import text

from app.core.config import Settings, get_settings
from app.core.errors import ApiError
from app.database import create_db_engine
from app.routers.auth import get_email_sender, get_google_verifier
from app.services.email_sender import BrevoEmailSender, EmailNotSent, create_email_sender
from app.services.google_identity import GoogleIdentity, GoogleTokenVerifier
from tests.conftest import PASSWORD, make_client
from tests.people import Person, refused

EMAIL = {"email_provider": "brevo", "email_from": "hello@example.test", "brevo_api_key": "not-a-real-key"}
NEW = "another horse 8"


class Mailbox:
    def __init__(self) -> None:
        self.sent: list[tuple[str, str]] = []
        self.broken = False

    def send(self, to, *, subject, text, html):
        if self.broken:
            raise EmailNotSent("down")
        self.sent.append((to, text))

    def code(self) -> str:
        return re.search(r"\b\d{6}\b", self.sent[-1][1]).group()


class FakeGoogle:
    """Tokens are the JSON of the identity; the real check is tested below."""

    def verify(self, id_token):
        data = json.loads(id_token)
        if data.pop("bad", False):
            raise ApiError(401, "google_token_invalid", "bad")
        return GoogleIdentity(**{"name": "Amel B", "authoritative": True, **data})


def google(sub="g-1", email="amel@example.test", **more) -> str:
    return json.dumps({"sub": sub, "email": email, **more})


@pytest.fixture
def mailbox():
    return Mailbox()


@pytest.fixture
def server(db_path, mailbox):
    with make_client(db_path) as c:
        c.app.dependency_overrides[get_settings] = lambda: Settings(
            _env_file=None, **EMAIL, google_client_ids="web-client"
        )
        c.app.dependency_overrides[get_email_sender] = lambda: mailbox
        c.app.dependency_overrides[get_google_verifier] = FakeGoogle
        yield c


@pytest.fixture
def sql(db_path):
    engine = create_db_engine(f"sqlite:///{db_path}")

    def run(statement, **values):
        with engine.begin() as conn:
            result = conn.execute(text(statement), values)
            return result.all() if result.returns_rows else None

    yield run
    engine.dispose()


def forget_time(sql):
    """As if every code had been asked for two hours ago (they stay valid)."""
    sql("UPDATE email_codes SET created_at = '2020-01-01 00:00:00'")


# ---- Verification ----
def test_a_new_account_verifies_before_it_publishes(server, mailbox, valid_listing, sql):
    assert server.get("/auth/options").json() == {"email_codes": True, "google_client_id": "web-client"}
    amel = Person(server, "Amel")
    me = amel.ok("GET", "/me")
    assert me["must_verify_email"] and not me["email_verified"]
    assert mailbox.sent[0][0] == amel.email
    assert server.get("/listings").status_code == 200 and amel.ok("GET", "/conversations") == []
    for method, path, body in (
        ("POST", "/listings", valid_listing),
        ("POST", "/conversations", {"listing_id": 1}),
        ("POST", "/conversations/1/messages", {"text": "Hi"}),
        ("POST", "/conversations/1/reservation", None),
        ("POST", "/reservations/1/accept", None),
        ("POST", "/conversations/1/offers", {"amount": 1}),
    ):
        refused(amel.call(method, path, json=body), 403, "email_not_verified")
    code = mailbox.code()
    ((stored,),) = sql("SELECT code_hash FROM email_codes")
    assert code not in stored and len(stored) == 64
    me = amel.ok("POST", "/auth/email/verify", {"code": code})
    assert me["email_verified"] and not me["must_verify_email"]
    amel.publish(valid_listing)


def test_a_code_has_few_attempts_a_short_life_and_one_use(server, mailbox, sql):
    amel = Person(server, "Amel")
    code = mailbox.code()
    wrong = f"{(int(code) + 1) % 1_000_000:06d}"
    path = "/auth/email/verify"
    for left in (4, 3, 2, 1):
        answer = amel.post(path, {"code": wrong})
        refused(answer, 422, "wrong_code")
        assert answer.json()["attempts_left"] == left
    refused(amel.post(path, {"code": wrong}), 409, "code_locked")
    refused(amel.post(path, {"code": code}), 409, "code_locked")
    # A new one, not at once, replaces the old one.
    answer = amel.post("/auth/email/code")
    refused(answer, 429, "code_recently_sent")
    assert 0 < answer.json()["retry_after"] <= 60
    forget_time(sql)
    amel.ok("POST", "/auth/email/code")
    assert len(mailbox.sent) == 2
    if mailbox.code() != code:
        refused(amel.post(path, {"code": code}), 422, "wrong_code")
    sql("UPDATE email_codes SET expires_at = '2020-01-01 00:00:00'")
    refused(amel.post(path, {"code": mailbox.code()}), 409, "code_expired")
    forget_time(sql)
    amel.ok("POST", "/auth/email/code")
    amel.ok("POST", path, {"code": mailbox.code()})
    sql("UPDATE users SET email_verified_at = NULL")
    refused(amel.post(path, {"code": mailbox.code()}), 409, "code_expired")  # used


def test_five_codes_an_hour(server, mailbox, sql):
    amel = Person(server, "Amel")
    for n in range(4):
        sql("UPDATE email_codes SET created_at = datetime(created_at, '-2 minutes')")
        amel.ok("POST", "/auth/email/code")
    sql("UPDATE email_codes SET created_at = datetime(created_at, '-2 minutes')")
    refused(amel.post("/auth/email/code"), 429, "too_many_codes")
    assert len(mailbox.sent) == 5


def test_an_email_that_cannot_be_sent_is_said(server, mailbox):
    mailbox.broken = True
    amel = Person(server, "Amel")  # the account exists all the same
    refused(amel.post("/auth/email/code"), 502, "email_not_sent")
    mailbox.broken = False
    amel.ok("POST", "/auth/email/code")  # no minute to wait after a failure


def test_a_mistyped_address_can_be_corrected_until_it_is_verified(server, mailbox):
    amel, bilal = Person(server, "Amel"), Person(server, "Bilal")
    path, body = "/auth/email/correct", {"email": "Amel.B@Example.test", "password": PASSWORD}
    refused(amel.post(path, {**body, "password": "wrong"}), 403, "wrong_password")
    refused(amel.post(path, {**body, "email": bilal.email}), 409, "email_taken")
    old = mailbox.sent[0][1]
    assert amel.ok("POST", path, body)["email"] == "amel.b@example.test"
    assert mailbox.sent[-1][0] == "amel.b@example.test"  # at once: the minute is for the same address
    old_code = re.search(r"\b\d{6}\b", old).group()
    answer = amel.post("/auth/email/verify", {"code": old_code})
    assert answer.status_code in (409, 422)  # the first address's code is worth nothing
    assert bilal.post(path, {"email": "a", "password": PASSWORD}).status_code == 422


def test_accounts_from_before_are_only_invited_to_verify(server, mailbox, sql, valid_listing):
    amel = Person(server, "Amel")
    sql("UPDATE users SET must_verify_email = 0")  # what the migration gives them
    assert not amel.ok("GET", "/me")["must_verify_email"] and not amel.ok("GET", "/me")["email_verified"]
    amel.publish(valid_listing)
    forget_time(sql)
    amel.ok("POST", "/auth/email/code")
    assert amel.ok("POST", "/auth/email/verify", {"code": mailbox.code()})["email_verified"]


def test_without_email_nothing_changes_for_registration(db_path, valid_listing):
    with make_client(db_path) as server:
        assert server.get("/auth/options").json() == {"email_codes": False, "google_client_id": None}
        amel = Person(server, "Amel")
        amel.publish(valid_listing)
        refused(amel.post("/auth/email/code"), 503, "email_not_configured")
        refused(server.post("/auth/password/forgot", json={"email": amel.email}), 503, "email_not_configured")
        refused(server.post("/auth/google", json={"id_token": "x" * 30}), 503, "google_not_configured")


# ---- Forgotten password ----
def test_resetting_a_forgotten_password(server, mailbox):
    amel = Person(server, "Amel")
    answers = [server.post("/auth/password/forgot", json={"email": e}) for e in (amel.email, "nobody@example.test")]
    assert [(a.status_code, a.content) for a in answers] == [(202, answers[0].content)] * 2
    assert [to for to, _ in mailbox.sent] == [amel.email] * 2  # verification, then reset
    body = {"email": amel.email, "code": mailbox.code(), "new_password": NEW}
    path = "/auth/password/reset"
    wrong = {**body, "code": f"{(int(body['code']) + 1) % 1_000_000:06d}"}
    # The same answer whether the account exists or not.
    for refusal in (wrong, {**body, "email": "nobody@example.test"}):
        refused(server.post(path, json=refusal), 409, "reset_code_invalid")
    assert server.post(path, json={**body, "new_password": "short"}).status_code == 422
    result = server.post(path, json=body)
    assert result.status_code == 200 and result.json()["user"]["email_verified"]
    refused(amel.get("/me"), 401, "session_expired")  # every phone is signed out
    refused(server.post(path, json=body), 409, "reset_code_invalid")
    login = lambda p: server.post("/auth/login", json={"email": amel.email, "password": p})  # noqa: E731
    refused(login(PASSWORD), 401, "invalid_credentials")
    assert login(NEW).status_code == 200


def test_a_verification_code_does_not_reset_a_password(server, mailbox):
    amel = Person(server, "Amel")
    body = {"email": amel.email, "code": mailbox.code(), "new_password": NEW}
    refused(server.post("/auth/password/reset", json=body), 409, "reset_code_invalid")


# ---- Google ----
def test_google_creates_an_account_then_finds_it(server, mailbox, valid_listing):
    first = server.post("/auth/google", json={"id_token": google(), "wilaya_id": "oran", "language": "fr"})
    assert first.status_code == 200, first.text
    me = first.json()["user"]
    assert first.json()["created"] and me["email_verified"] and not me["has_password"] and me["google_linked"]
    assert (me["display_name"], me["wilaya_id"], me["language"]) == ("Amel B", "oran", "fr") and mailbox.sent == []
    # The account follows Google's number, not the address.
    again = server.post("/auth/google", json={"id_token": google(email="new@example.test")}).json()
    assert again["user"]["id"] == me["id"] and not again["created"]
    refused(server.post("/auth/google", json={"id_token": google(bad=True)}), 401, "google_token_invalid")
    refused(server.post("/auth/login", json={"email": me["email"], "password": "none"}), 401, "invalid_credentials")


def test_google_never_takes_over_an_unverified_account(server, mailbox):
    """Somebody may have registered with a stranger's address."""
    amel = Person(server, "Amel")
    refused(server.post("/auth/google", json={"id_token": google()}), 409, "link_required")
    refused(server.post("/auth/google", json={"id_token": google(), "password": "guess"}), 401, "invalid_credentials")
    linked = server.post("/auth/google", json={"id_token": google(), "password": PASSWORD}).json()["user"]
    assert linked["id"] == amel.id and linked["email_verified"] and linked["has_password"]
    refused(server.post("/auth/google", json={"id_token": google(sub="g-2")}), 409, "google_other_account")


def test_google_links_a_verified_account_by_itself(server, mailbox):
    amel = Person(server, "Amel")
    amel.ok("POST", "/auth/email/verify", {"code": mailbox.code()})
    # Not when Google does not run the mailbox.
    refused(server.post("/auth/google", json={"id_token": google(authoritative=False)}), 409, "link_required")
    assert server.post("/auth/google", json={"id_token": google()}).json()["user"]["id"] == amel.id


def test_linking_from_the_settings(server, mailbox):
    amel, bilal = Person(server, "Amel"), Person(server, "Bilal")
    assert amel.ok("PUT", "/me/google", {"id_token": google(email="other@example.test")})["google_linked"]
    assert not amel.ok("GET", "/me")["email_verified"]  # another address proves nothing
    refused(bilal.call("PUT", "/me/google", json={"id_token": google()}), 409, "google_already_linked")
    refused(amel.call("PUT", "/me/google", json={"id_token": google(sub="g-9")}), 409, "google_other_account")
    assert not amel.ok("DELETE", "/me/google")["google_linked"]


def test_an_account_without_a_password(server):
    token = server.post("/auth/google", json={"id_token": google()}).json()["token"]
    call = lambda m, p, b=None: server.request(m, p, json=b, headers={"Authorization": f"Bearer {token}"})  # noqa: E731
    refused(call("DELETE", "/me/google"), 409, "password_needed")
    refused(call("POST", "/auth/password", {"new_password": NEW}), 403, "wrong_password")
    refused(call("POST", "/me/delete", {}), 403, "wrong_password")
    stranger = {"new_password": NEW, "google_id_token": google(sub="g-2")}
    refused(call("POST", "/auth/password", stranger), 403, "google_other_account")
    assert call("POST", "/auth/password", {"new_password": NEW, "google_id_token": google()}).status_code == 204
    assert call("GET", "/me").json()["has_password"]
    assert call("POST", "/me/delete", {"google_id_token": google()}).status_code == 204
    assert server.post("/auth/google", json={"id_token": google()}).json()["created"]  # a new start


def test_the_real_check_of_a_google_token(monkeypatch):
    """Google's library with keys of our own instead of Google's."""
    import datetime

    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import rsa
    from cryptography.x509.oid import NameOID
    from google.auth import crypt, jwt

    def key():
        private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "test")])
        now = datetime.datetime.now(datetime.timezone.utc)
        cert = (
            x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(private.public_key())
            .serial_number(1).not_valid_before(now - datetime.timedelta(days=1))
            .not_valid_after(now + datetime.timedelta(days=1)).sign(private, hashes.SHA256())
        )  # fmt: skip
        pem = private.private_bytes(
            serialization.Encoding.PEM, serialization.PrivateFormat.TraditionalOpenSSL, serialization.NoEncryption()
        )
        return crypt.RSASigner.from_string(pem, key_id="k1"), cert.public_bytes(serialization.Encoding.PEM).decode()

    signer, cert = key()
    forger, _ = key()

    class Keys:
        status, headers, data = 200, {}, json.dumps({"k1": cert}).encode()

    verifier = GoogleTokenVerifier(["web-client"], request=lambda *a, **k: Keys)
    now = int(time.time())
    claims = {
        "iss": "https://accounts.google.com", "aud": "web-client", "sub": "42", "email": "Amel@gmail.com",
        "email_verified": True, "name": "Amel", "iat": now, "exp": now + 600,
    }  # fmt: skip
    token = lambda by=signer, **more: jwt.encode(by, {**claims, **more}).decode()  # noqa: E731
    found = verifier.verify(token())
    assert (found.sub, found.email, found.authoritative) == ("42", "amel@gmail.com", True)
    assert not verifier.verify(token(email="amel@example.test")).authoritative
    assert verifier.verify(token(email="amel@example.test", hd="example.test")).authoritative
    for bad in (
        token(by=forger), token(aud="another-app"), token(iss="https://evil.test"),
        token(iat=now - 900, exp=now - 300), "not.a.token", token()[:-4] + "AAAA",
    ):  # fmt: skip
        with pytest.raises(ApiError) as refusal:
            verifier.verify(bad)
        assert refusal.value.code == "google_token_invalid"
    with pytest.raises(ApiError) as refusal:
        verifier.verify(token(email_verified=False))
    assert refusal.value.code == "google_email_unverified"


# ---- The email provider ----
def test_what_is_sent_to_brevo():
    received = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["content-length"])))
            received.append((self.headers["api-key"], body))
            ok = len(received) == 1
            answer = b'{"messageId":"1"}' if ok else b'{"code":"unauthorized","message":"amel@example.test"}'
            self.send_response(201 if ok else 401)
            self.send_header("content-length", str(len(answer)))
            self.end_headers()
            self.wfile.write(answer)

        def log_message(self, *args):
            pass

    api = HTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=api.serve_forever, daemon=True).start()
    try:
        sender = BrevoEmailSender(Settings(_env_file=None, **EMAIL), url=f"http://127.0.0.1:{api.server_port}/")
        sender.send("amel@example.test", subject="S", text="T", html="<p>T</p>")
        assert received[0] == (
            "not-a-real-key",
            {
                "sender": {"name": "Iterra", "email": "hello@example.test"},
                "to": [{"email": "amel@example.test"}],
                "subject": "S", "textContent": "T", "htmlContent": "<p>T</p>",
            },
        )  # fmt: skip
        with pytest.raises(EmailNotSent) as refusal:
            sender.send("amel@example.test", subject="S", text="T", html="H")
        assert "unauthorized" in str(refusal.value) and "amel@" not in str(refusal.value)
    finally:
        api.shutdown()
    with pytest.raises(EmailNotSent):
        sender.send("amel@example.test", subject="S", text="T", html="H")


def test_email_is_off_until_it_is_complete():
    assert create_email_sender(Settings(_env_file=None)) is None
    assert create_email_sender(Settings(_env_file=None, email_provider="brevo", email_from="a@b.test")) is None
    assert create_email_sender(Settings(_env_file=None, email_provider="smtp", email_from="a@b.test")) is None
    assert create_email_sender(Settings(_env_file=None, **EMAIL)) is not None
