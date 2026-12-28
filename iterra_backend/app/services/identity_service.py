"""Proving who somebody is without their password: codes sent by email, and
Google. Registration, passwords and sessions are in UserService.

Rules of the codes: six random digits, only a salted hash is stored, valid 15
minutes and 5 attempts, used once; asking for a new one ends the previous one;
one per minute and five per hour for each account and purpose.
"""

import logging
from datetime import timedelta

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.clock import as_utc, utcnow
from app.core.errors import ApiError, conflict, forbidden
from app.core.security import hash_handover_code, new_handover_code, new_salt, same_digest
from app.models.email_code import EmailCodeRecord
from app.models.user import UserRecord
from app.repositories.user_repository import UserRepository
from app.schemas.user import AuthResult, GoogleLogin, Me
from app.services.email_sender import EmailNotSent, EmailSender
from app.services.email_texts import code_email
from app.services.google_identity import GoogleIdentity, GoogleVerifier
from app.services.user_service import NO_PASSWORD, UserService

logger = logging.getLogger("iterra.identity")

CODE_LIFETIME = timedelta(minutes=15)
CODE_ATTEMPTS = 5
RESEND_AFTER = timedelta(seconds=60)
MAX_CODES_PER_HOUR = 5


class IdentityService:
    def __init__(
        self, db: Session, users: UserService, *, sender: EmailSender | None, google: GoogleVerifier | None
    ) -> None:
        self._db = db
        self._users = users
        self._repo = UserRepository(db)
        self._sender = sender
        self._google = google

    # ---- Codes ----
    def _require_sender(self) -> EmailSender:
        if self._sender is None:
            raise ApiError(503, "email_not_configured", "This server cannot send emails.")
        return self._sender

    def _new_code(self, user: UserRecord, purpose: str, *, at_once: bool = False) -> str:
        """Stores a new code and returns it. The caller sends it. `at_once`: the
        address was just corrected, only the hourly limit applies."""
        self._repo.lock(user.id)  # two requests cannot both pass the limits
        now = utcnow()
        mine = (EmailCodeRecord.user_id == user.id, EmailCodeRecord.purpose == purpose)
        recent, last = self._db.execute(
            select(func.count(), func.max(EmailCodeRecord.created_at)).where(
                *mine, EmailCodeRecord.created_at > now - timedelta(hours=1)
            )
        ).one()
        if not at_once and last is not None and (wait := as_utc(last) + RESEND_AFTER - now) > timedelta():
            self._db.rollback()
            seconds = int(wait.total_seconds()) + 1
            raise ApiError(429, "code_recently_sent", "Wait before asking for a new code.", extra={"retry_after": seconds})
        if recent >= MAX_CODES_PER_HOUR:
            self._db.rollback()
            raise ApiError(429, "too_many_codes", "Too many codes were sent. Try again in an hour.")
        self._close_codes(user.id, purpose)
        code, salt = new_handover_code(), new_salt()
        self._db.add(
            EmailCodeRecord(
                user_id=user.id,
                purpose=purpose,
                code_hash=hash_handover_code(code, salt),
                code_salt=salt,
                attempts_left=CODE_ATTEMPTS,
                created_at=now,
                expires_at=now + CODE_LIFETIME,
            )
        )
        self._db.commit()
        return code

    def _close_codes(self, user_id: int, purpose: str) -> None:
        self._db.execute(
            update(EmailCodeRecord)
            .where(
                EmailCodeRecord.user_id == user_id,
                EmailCodeRecord.purpose == purpose,
                EmailCodeRecord.closed_at.is_(None),
            )
            .values(closed_at=utcnow())
        )

    def _send(self, to: str, purpose: str, language: str, code: str) -> None:
        assert self._sender is not None
        self._sender.send(to, **code_email(purpose, language, code, int(CODE_LIFETIME.total_seconds() // 60)))

    def _use_code(self, user_id: int, purpose: str, code: str) -> None:
        """Accepts the current code once, or raises. A wrong one costs an
        attempt, counted even though the request fails."""
        self._repo.lock(user_id)
        row = self._db.scalar(
            select(EmailCodeRecord)
            .where(
                EmailCodeRecord.user_id == user_id,
                EmailCodeRecord.purpose == purpose,
                EmailCodeRecord.closed_at.is_(None),
            )
            .order_by(EmailCodeRecord.id.desc())
            .limit(1)
            .execution_options(populate_existing=True)
        )
        if row is None or as_utc(row.expires_at) <= utcnow():
            raise conflict("code_expired", "This code has expired. Ask for a new one.")
        if row.attempts_left <= 0:
            raise conflict("code_locked", "Too many wrong codes. Ask for a new one.", attempts_left=0)
        if not same_digest(hash_handover_code(code, row.code_salt), row.code_hash):
            row.attempts_left -= 1
            left = row.attempts_left
            self._db.commit()
            if left <= 0:
                raise conflict("code_locked", "Too many wrong codes. Ask for a new one.", attempts_left=0)
            raise ApiError(422, "wrong_code", "Wrong code.", extra={"attempts_left": left})
        row.closed_at = utcnow()

    # ---- Email verification ----
    def send_verification(self, user: UserRecord, *, at_once: bool = False) -> None:
        self._require_sender()
        if user.email_verified_at is not None:
            return
        code = self._new_code(user, "verify", at_once=at_once)
        try:
            self._send(user.email or "", "verify", user.language, code)
        except EmailNotSent as exc:
            logger.error("Verification code not sent: %s", exc)
            # Not the person's fault: they may ask again at once.
            self._forget_last(user.id, "verify")
            raise ApiError(502, "email_not_sent", "The email could not be sent. Try again later.") from None

    def _forget_last(self, user_id: int, purpose: str) -> None:
        row = self._db.scalar(
            select(EmailCodeRecord)
            .where(EmailCodeRecord.user_id == user_id, EmailCodeRecord.purpose == purpose)
            .order_by(EmailCodeRecord.id.desc())
            .limit(1)
        )
        if row is not None:
            self._db.delete(row)
            self._db.commit()

    def send_first_code(self, user_id: int) -> None:
        """After a registration or a corrected address, in the background: a failure is logged, and
        the app offers to send the code again."""
        user = self._repo.by_id(user_id)
        if user is None or self._sender is None:
            return
        try:
            self.send_verification(user, at_once=True)
        except ApiError as exc:
            logger.warning("First verification code: %s", exc.code)

    def verify_email(self, user: UserRecord, code: str) -> Me:
        if user.email_verified_at is None:
            self._use_code(user.id, "verify", code)
            user.email_verified_at = utcnow()
            self._db.commit()
        return self._users.me(user)

    def correct_email(self, user: UserRecord, email: str, password: str) -> Me:
        """A typo made at registration: the address may be corrected as long as
        it was never verified."""
        if user.email_verified_at is not None:
            raise conflict("email_verified", "This address is already verified.")
        self._users.require_password(user, password)
        if email != user.email:
            if self._repo.by_email(email) is not None:
                raise conflict("email_taken", "An account already uses this email.")
            user.email = email
            for purpose in ("verify", "reset"):
                self._close_codes(user.id, purpose)
            try:
                self._db.commit()
            except IntegrityError:
                self._db.rollback()
                raise conflict("email_taken", "An account already uses this email.") from None
        return self._users.me(user)

    # ---- Forgotten password ----
    def require_email(self) -> None:
        self._require_sender()

    def send_reset(self, email: str) -> None:
        """In the background, after the answer: neither the answer nor its
        delay tells whether an account uses this address."""
        user = self._repo.by_email(email)
        if user is None:
            return
        try:
            code = self._new_code(user, "reset")
            self._send(email, "reset", user.language, code)
        except ApiError as exc:
            logger.info("Password reset code not sent: %s", exc.code)
        except EmailNotSent as exc:
            logger.error("Password reset code not sent: %s", exc)
            self._forget_last(user.id, "reset")

    def reset_password(self, email: str, code: str, new_password: str) -> AuthResult:
        """Every failure gives the same answer, account or not."""
        refused = conflict("reset_code_invalid", "This code is wrong or has expired.")
        user = self._repo.by_email(email)
        if user is None:
            raise refused
        try:
            self._use_code(user.id, "reset", code)
        except ApiError:
            raise refused from None
        # Whoever reads the mailbox owns the address.
        user.email_verified_at = user.email_verified_at or utcnow()
        self._users.set_password(user, new_password, keep_session=None)
        return self._users.open_session(user)

    # ---- Google ----
    def _identity(self, id_token: str) -> GoogleIdentity:
        if self._google is None:
            raise ApiError(503, "google_not_configured", "Google sign-in is not available on this server.")
        return self._google.verify(id_token)

    def google_login(self, data: GoogleLogin) -> AuthResult:
        """Signs in with Google: the linked account, else the account with the
        same address once it is certain that both belong to the same person,
        else a new account."""
        google = self._identity(data.id_token)
        user = self._repo.by_google_sub(google.sub)
        if user is not None:
            return self._users.open_session(user)
        user = self._repo.by_email(google.email)
        if user is None:
            result = self._users.register_with_google(
                email=google.email, name=google.name, sub=google.sub, wilaya_id=data.wilaya_id, language=data.language
            )
            return result.model_copy(update={"created": True})
        if user.google_sub is not None:
            raise conflict("google_other_account", "Another Google account is linked to this address.")
        # Linked by itself only when both sides prove the address. Otherwise
        # somebody could register a stranger's address and wait for them.
        if user.email_verified_at is None or not google.authoritative:
            if data.password is None:
                raise conflict("link_required", "An account uses this address. Its password is needed to link Google.")
            self._users.check_password(google.email, data.password)
        self._link(user, google)
        return self._users.open_session(user)

    def google_link(self, user: UserRecord, id_token: str) -> Me:
        google = self._identity(id_token)
        owner = self._repo.by_google_sub(google.sub)
        if owner is not None and owner.id != user.id:
            raise conflict("google_already_linked", "This Google account is linked to another Iterra account.")
        if user.google_sub not in (None, google.sub):
            raise conflict("google_other_account", "Another Google account is already linked.")
        self._link(user, google)
        return self._users.me(user)

    def _link(self, user: UserRecord, google: GoogleIdentity) -> None:
        user.google_sub = google.sub
        if google.email == user.email and google.authoritative:
            user.email_verified_at = user.email_verified_at or utcnow()
        try:
            self._db.commit()
        except IntegrityError:
            self._db.rollback()
            raise conflict("google_already_linked", "This Google account is linked to another Iterra account.") from None

    def google_unlink(self, user: UserRecord) -> Me:
        if user.password_hash == NO_PASSWORD:
            raise conflict("password_needed", "Choose a password first, or you could not sign in any more.")
        user.google_sub = None
        self._db.commit()
        return self._users.me(user)

    def identify(self, email: str, password: str, google_id_token: str | None) -> UserRecord:
        """Who is asking, without signing them in."""
        if google_id_token:
            user = self._repo.by_google_sub(self._identity(google_id_token).sub)
            if user is None:
                raise ApiError(401, "invalid_credentials", "No account is linked to this Google account.")
            return user
        user = self._users.check_password(email, password)
        self._db.commit()
        return user

    # ---- Before something that cannot be undone ----
    def prove(self, user: UserRecord, password: str, google_id_token: str | None) -> None:
        """The person holding the phone is the account's owner: by password,
        or by signing in to the linked Google account again."""
        if google_id_token and user.google_sub is not None:
            if self._identity(google_id_token).sub != user.google_sub:
                raise forbidden("google_other_account", "This is not the Google account linked here.")
            return
        self._users.require_password(user, password)
