"""HTTP routes of registration, login and sessions."""

from fastapi import APIRouter, Depends, status

from app.core.deps import CallerDep, UserServiceDep, limit_auth_requests
from app.schemas.common import ErrorBody
from app.schemas.user import AuthResult, LoginRequest, PasswordChange, RegisterRequest

router = APIRouter(prefix="/auth", tags=["accounts"])

_LIMITED = [Depends(limit_auth_requests)]


@router.post(
    "/register",
    response_model=AuthResult,
    status_code=status.HTTP_201_CREATED,
    dependencies=_LIMITED,
    summary="Create an account and sign in",
    responses={409: {"model": ErrorBody, "description": "email_taken or username_taken"}},
)
def register(data: RegisterRequest, users: UserServiceDep) -> AuthResult:
    return users.register(data)


@router.post(
    "/login",
    response_model=AuthResult,
    dependencies=_LIMITED,
    summary="Sign in",
    responses={
        401: {"model": ErrorBody, "description": "invalid_credentials"},
        429: {"model": ErrorBody, "description": "too_many_attempts"},
    },
)
def login(data: LoginRequest, users: UserServiceDep) -> AuthResult:
    return users.login(data.email, data.password)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT, summary="End this session")
def logout(caller: CallerDep, users: UserServiceDep) -> None:
    users.logout(caller.session)


@router.post(
    "/password",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Change the password and sign out every other phone",
    responses={403: {"model": ErrorBody, "description": "wrong_password"}},
)
def change_password(data: PasswordChange, caller: CallerDep, users: UserServiceDep) -> None:
    users.change_password(caller.user, caller.session, data.current_password, data.new_password)
