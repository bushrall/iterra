"""HTTP routes of registration, login, verification and sessions."""

from typing import Annotated

from fastapi import APIRouter, BackgroundTasks, Depends, status

from app.core.deps import CallerDep, DbDep, SettingsDep, UserServiceDep, get_owner_account, limit_auth_requests
from app.core.config import Settings
from app.models.user import UserRecord
from app.schemas.common import ErrorBody
from app.schemas.moderation import AppealRead
from app.schemas.user import (
    AuthOptions,
    AuthResult,
    EmailCode,
    EmailCorrection,
    GoogleLogin,
    LoginRequest,
    Me,
    PasswordChange,
    PasswordForgotten,
    PasswordReset,
    RegisterRequest,
    SuspensionAppeal,
)
from app.services.appeal_service import AppealService
from app.services.email_sender import EmailSender, create_email_sender
from app.services.google_identity import GoogleTokenVerifier, GoogleVerifier
from app.services.identity_service import IdentityService

router = APIRouter(prefix="/auth", tags=["accounts"])

_LIMITED = [Depends(limit_auth_requests)]


def get_email_sender(settings: SettingsDep) -> EmailSender | None:
    return create_email_sender(settings)


def get_google_verifier(settings: SettingsDep) -> GoogleVerifier | None:
    ids = settings.google_client_id_list
    return GoogleTokenVerifier(ids) if ids else None


def get_identity(
    db: DbDep,
    users: UserServiceDep,
    sender: Annotated[EmailSender | None, Depends(get_email_sender)],
    google: Annotated[GoogleVerifier | None, Depends(get_google_verifier)],
) -> IdentityService:
    return IdentityService(db, users, sender=sender, google=google)


IdentityDep = Annotated[IdentityService, Depends(get_identity)]


def _must_verify(settings: Settings) -> bool:
    return settings.email_configured and settings.require_verified_email


@router.get("/options", response_model=AuthOptions, summary="Which ways to sign in this server offers")
def options(settings: SettingsDep) -> AuthOptions:
    ids = settings.google_client_id_list
    return AuthOptions(email_codes=settings.email_configured, google_client_id=ids[0] if ids else None)


@router.post(
    "/register",
    response_model=AuthResult,
    status_code=status.HTTP_201_CREATED,
    dependencies=_LIMITED,
    summary="Create an account and sign in",
    description="When email is configured, a verification code is sent and `user.must_verify_email` is true.",
    responses={409: {"model": ErrorBody, "description": "email_taken or username_taken"}},
)
def register(
    data: RegisterRequest,
    users: UserServiceDep,
    identity: IdentityDep,
    settings: SettingsDep,
    background: BackgroundTasks,
) -> AuthResult:
    result = users.register(data, must_verify=_must_verify(settings))
    background.add_task(identity.send_first_code, result.user.id)
    return result


@router.post(
    "/login",
    response_model=AuthResult,
    dependencies=_LIMITED,
    summary="Sign in",
    responses={
        401: {"model": ErrorBody, "description": "invalid_credentials"},
        403: {"model": ErrorBody, "description": "account_suspended, with `until`, `reason`, `appeal` and `can_appeal`"},
        429: {"model": ErrorBody, "description": "too_many_attempts"},
    },
)
def login(data: LoginRequest, users: UserServiceDep) -> AuthResult:
    return users.login(data.email, data.password)


@router.post(
    "/google",
    response_model=AuthResult,
    dependencies=_LIMITED,
    summary="Sign in or register with a Google ID token",
    responses={
        401: {"model": ErrorBody, "description": "google_token_invalid"},
        409: {"model": ErrorBody, "description": "link_required: send the account's password as well"},
        503: {"model": ErrorBody, "description": "google_not_configured"},
    },
)
def google_login(data: GoogleLogin, identity: IdentityDep) -> AuthResult:
    return identity.google_login(data)


@router.post(
    "/appeal",
    response_model=AppealRead,
    status_code=status.HTTP_201_CREATED,
    dependencies=_LIMITED,
    summary="Appeal a suspension: for somebody who cannot sign in, who proves who they are the same way",
    responses={
        401: {"model": ErrorBody, "description": "invalid_credentials"},
        404: {"model": ErrorBody, "description": "The account is not suspended"},
        409: {"model": ErrorBody, "description": "already_appealed or appeal_too_late"},
    },
)
def appeal_suspension(
    data: SuspensionAppeal,
    identity: IdentityDep,
    db: DbDep,
    owner: Annotated[UserRecord | None, Depends(get_owner_account)],
) -> AppealRead:
    user = identity.identify(data.email, data.password, data.google_id_token)
    return AppealService(db).appeal_suspension(user, data.message, owner=owner)


# ---- Email verification ----
@router.post(
    "/email/code",
    status_code=status.HTTP_204_NO_CONTENT,
    dependencies=_LIMITED,
    summary="Send me a new verification code",
    responses={
        429: {"model": ErrorBody, "description": "code_recently_sent, with `retry_after` seconds, or too_many_codes"},
        502: {"model": ErrorBody, "description": "email_not_sent"},
        503: {"model": ErrorBody, "description": "email_not_configured"},
    },
)
def send_code(caller: CallerDep, identity: IdentityDep) -> None:
    identity.send_verification(caller.user)


@router.post(
    "/email/verify",
    response_model=Me,
    dependencies=_LIMITED,
    summary="Verify my address with the code",
    responses={
        409: {"model": ErrorBody, "description": "code_expired or code_locked"},
        422: {"model": ErrorBody, "description": "wrong_code, with `attempts_left`"},
    },
)
def verify_email(data: EmailCode, caller: CallerDep, identity: IdentityDep) -> Me:
    return identity.verify_email(caller.user, data.code)


@router.post(
    "/email/correct",
    response_model=Me,
    dependencies=_LIMITED,
    summary="Correct an address that was never verified, and get a code",
    responses={403: {"model": ErrorBody, "description": "wrong_password"}, 409: {"model": ErrorBody}},
)
def correct_email(data: EmailCorrection, caller: CallerDep, identity: IdentityDep, background: BackgroundTasks) -> Me:
    result = identity.correct_email(caller.user, data.email, data.password)
    background.add_task(identity.send_first_code, caller.id)
    return result


# ---- Passwords ----
@router.post(
    "/password/forgot",
    status_code=status.HTTP_202_ACCEPTED,
    dependencies=_LIMITED,
    summary="Send a code to choose a new password",
    description="Always the same answer, whether an account uses this address or not.",
    responses={503: {"model": ErrorBody, "description": "email_not_configured"}},
)
def forgot_password(data: PasswordForgotten, identity: IdentityDep, background: BackgroundTasks) -> dict[str, str]:
    identity.require_email()
    background.add_task(identity.send_reset, data.email)
    return {"status": "accepted"}


@router.post(
    "/password/reset",
    response_model=AuthResult,
    dependencies=_LIMITED,
    summary="Choose a new password with the code; every phone is signed out, this one signed in",
    responses={409: {"model": ErrorBody, "description": "reset_code_invalid"}},
)
def reset_password(data: PasswordReset, identity: IdentityDep) -> AuthResult:
    return identity.reset_password(data.email, data.code, data.new_password)


@router.post(
    "/password",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Change the password and sign out every other phone",
    responses={403: {"model": ErrorBody, "description": "wrong_password"}},
)
def change_password(data: PasswordChange, caller: CallerDep, users: UserServiceDep, identity: IdentityDep) -> None:
    identity.prove(caller.user, data.current_password, data.google_id_token)
    users.set_password(caller.user, data.new_password, keep_session=caller.session.id)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT, summary="End this session")
def logout(caller: CallerDep, users: UserServiceDep) -> None:
    users.logout(caller.session)
