"""Password hashing, session tokens and handover codes (standard library only).

- Passwords: scrypt with a random salt per password. The parameters are stored
  with the hash, so they can be raised later without locking anyone out.
- Session tokens: 256 random bits, given to the phone once. The database keeps
  only their SHA-256, so a leaked database does not contain usable sessions.
- Handover codes: six random digits, stored as a salted HMAC. Six digits can be
  guessed offline, so the real protection is their short life, the attempt
  limit and single use (see app.services.handover_service).
"""

import base64
import hashlib
import hmac
import secrets
import threading

_N, _R, _P = 2**14, 8, 5
_MAXMEM = 64 * 1024 * 1024
# One scrypt call needs 16 MB: cap how many run together on a small server.
_slots = threading.BoundedSemaphore(4)


def _scrypt(password: str, salt: bytes, n: int, r: int, p: int) -> bytes:
    with _slots:
        return hashlib.scrypt(password.encode("utf-8"), salt=salt, n=n, r=r, p=p, maxmem=_MAXMEM, dklen=32)


def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    digest = _scrypt(password, salt, _N, _R, _P)
    b64 = lambda b: base64.b64encode(b).decode("ascii")  # noqa: E731
    return f"scrypt${_N}${_R}${_P}${b64(salt)}${b64(digest)}"


def verify_password(password: str, stored: str) -> bool:
    try:
        scheme, n, r, p, salt, digest = stored.split("$")
        if scheme != "scrypt":
            return False
        expected = base64.b64decode(digest)
        actual = _scrypt(password, base64.b64decode(salt), int(n), int(r), int(p))
    except ValueError:
        return False
    return hmac.compare_digest(actual, expected)


# Checked when the email is unknown, so the answer takes as long as for a real
# account and does not reveal which emails are registered.
_DUMMY_HASH = hash_password(secrets.token_hex(16))


def waste_time_like_a_login(password: str) -> None:
    verify_password(password, _DUMMY_HASH)


def new_session_token() -> str:
    return secrets.token_urlsafe(32)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def new_handover_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def new_salt() -> str:
    return secrets.token_hex(16)


def hash_handover_code(code: str, salt: str) -> str:
    return hmac.new(bytes.fromhex(salt), code.encode("ascii"), hashlib.sha256).hexdigest()


def same_digest(a: str, b: str) -> bool:
    return hmac.compare_digest(a, b)
