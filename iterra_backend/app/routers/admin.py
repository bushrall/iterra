"""HTTP routes of the moderators. Everybody else gets 404: the answer does
not even say that these routes exist. The routes of the owner answer 404 to
the other moderators as well."""

import logging
from typing import Annotated, Literal

from fastapi import APIRouter, BackgroundTasks, Depends, Query

from app.core.deps import Caller, DbDep, UserServiceDep, get_moderator, get_owner
from app.routers.auth import get_email_sender
from app.schemas.common import ErrorBody
from app.schemas.moderation import (
    ActionPage,
    AdminAppeal,
    AdminAppealPage,
    AdminReportDetail,
    AdminReportPage,
    AppealDecision,
    AppealStatus,
    Decision,
    Overview,
)
from app.schemas.social import ReportStatus
from app.services.email_sender import EmailNotSent, EmailSender
from app.services.moderation_service import ModerationService

logger = logging.getLogger("iterra.moderation")

ModeratorDep = Annotated[Caller, Depends(get_moderator)]
OwnerDep = Annotated[Caller, Depends(get_owner)]

router = APIRouter(
    prefix="/admin",
    tags=["moderation"],
    dependencies=[Depends(get_moderator)],
    responses={404: {"model": ErrorBody, "description": "Unknown, or the caller may not do this"}},
)


def get_moderation(
    db: DbDep,
    users: UserServiceDep,
    background: BackgroundTasks,
    sender: Annotated[EmailSender | None, Depends(get_email_sender)],
) -> ModerationService:
    def send(to: str, letter: dict[str, str]) -> None:
        assert sender is not None
        try:
            sender.send(to, **letter)
        except EmailNotSent as exc:  # the decision stands, and is told in the app
            logger.error("Moderation notice not sent: %s", exc)

    mail = (lambda to, letter: background.add_task(send, to, letter)) if sender is not None else None
    return ModerationService(db, users, mail=mail)


ServiceDep = Annotated[ModerationService, Depends(get_moderation)]
BeforeId = Annotated[int | None, Query(ge=1)]
Limit = Annotated[int, Query(ge=1, le=100)]


@router.get("/overview", response_model=Overview, summary="The figures of the dashboard")
def overview(service: ServiceDep) -> Overview:
    return service.overview()


# ---- Reports ----
@router.get("/reports", response_model=AdminReportPage, summary="Reports, newest first")
def reports(
    service: ServiceDep,
    status: ReportStatus | None = None,
    target: Literal["listing", "person", "handover"] | None = None,
    reason: Annotated[str | None, Query(max_length=32)] = None,
    q: Annotated[str, Query(max_length=100, description="A report number, a name, an item or words of the report.")] = "",
    before_id: BeforeId = None,
    limit: Limit = 50,
) -> AdminReportPage:
    return service.page(status=status, target=target, reason=reason, text=q, before_id=before_id, limit=limit)


@router.get("/reports/{report_id}", response_model=AdminReportDetail, summary="A report, with the account and the listing")
def report(report_id: int, service: ServiceDep) -> AdminReportDetail:
    return service.read(report_id)


@router.post(
    "/reports/{report_id}/decision",
    response_model=AdminReportDetail,
    summary="Record a decision and apply it",
    responses={403: {"model": ErrorBody, "description": "owner_only or not_on_moderators"}},
)
def decide(report_id: int, data: Decision, moderator: ModeratorDep, service: ServiceDep) -> AdminReportDetail:
    return service.decide(moderator.user, report_id, data)


# ---- For the owner ----
@router.get("/appeals", response_model=AdminAppealPage, summary="Appeals, newest first (owner)")
def appeals(
    _owner: OwnerDep, service: ServiceDep, status: AppealStatus | None = None, before_id: BeforeId = None, limit: Limit = 50
) -> AdminAppealPage:
    return service.appeals(status=status, before_id=before_id, limit=limit)


@router.get("/appeals/{appeal_id}", response_model=AdminAppeal, summary="An appeal and the decision it is about (owner)")
def appeal(appeal_id: int, _owner: OwnerDep, service: ServiceDep) -> AdminAppeal:
    return service.appeal(appeal_id)


@router.post(
    "/appeals/{appeal_id}/decision",
    response_model=AdminAppeal,
    summary="Answer an appeal; accepting it takes the decision back (owner)",
    responses={409: {"model": ErrorBody, "description": "appeal_closed, or photo_expired when the photos are gone"}},
)
def answer_appeal(appeal_id: int, data: AppealDecision, owner: OwnerDep, service: ServiceDep) -> AdminAppeal:
    return service.answer_appeal(owner.user, appeal_id, data)


@router.get("/actions", response_model=ActionPage, summary="The audit log: every decision, newest first (owner)")
def actions(
    _owner: OwnerDep,
    service: ServiceDep,
    user_id: int | None = None,
    action: Annotated[str | None, Query(max_length=24)] = None,
    before_id: BeforeId = None,
    limit: Limit = 50,
) -> ActionPage:
    return service.history(before_id=before_id, limit=limit, user_id=user_id, action=action)
