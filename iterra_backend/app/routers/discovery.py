"""HTTP routes of Picked for you, similar items and saved drafts."""

from typing import Annotated

from fastapi import APIRouter, Path, Query, status

from app.core.deps import CallerDep, DbDep, ViewerDep
from app.schemas.common import ErrorBody
from app.schemas.draft import DraftRead, DraftWrite
from app.schemas.taste import Activity, Feedback, RecommendationPage, SimilarPage
from app.services.draft_service import DraftService
from app.services.recommendation_service import RecommendationService
from app.services.similar_service import SimilarService

router = APIRouter()

DraftId = Annotated[str, Path(pattern=r"^[A-Za-z0-9_-]{2,64}$")]


@router.get(
    "/listings/{listing_id}/similar",
    response_model=SimilarPage,
    tags=["listings"],
    summary="Items comparable to this one, closest first",
    responses={404: {"model": ErrorBody}},
)
def similar(
    listing_id: int,
    db: DbDep,
    viewer: ViewerDep,
    limit: Annotated[int, Query(ge=1, le=50)] = 20,
    offset: Annotated[int, Query(ge=0)] = 0,
    same_size: Annotated[bool, Query(description="Only items in the same size.")] = False,
) -> SimilarPage:
    return SimilarService(db).page(listing_id, viewer, limit=limit, offset=offset, same_size=same_size)


# ---- Picked for you ----
@router.get(
    "/me/recommendations",
    response_model=RecommendationPage,
    tags=["recommendations"],
    summary="Picked for me",
    responses={409: {"model": ErrorBody, "description": "feed_changed: start again without a cursor"}},
)
def recommendations(
    caller: CallerDep,
    db: DbDep,
    limit: Annotated[int, Query(ge=1, le=50)] = 20,
    cursor: Annotated[str | None, Query(max_length=40)] = None,
    refresh: Annotated[bool, Query(description="Calculate a new feed now.")] = False,
) -> RecommendationPage:
    return RecommendationService(db).page(caller.user, cursor=cursor, limit=limit, refresh=refresh)


@router.post(
    "/me/activity",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["recommendations"],
    summary="What I saw, opened and searched, for my recommendations only",
)
def activity(data: Activity, caller: CallerDep, db: DbDep) -> None:
    RecommendationService(db).record(caller.user, data)


@router.put(
    "/me/recommendations/feedback/{listing_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["recommendations"],
    summary="Not interested, or more or less like this",
)
def feedback(listing_id: int, data: Feedback, caller: CallerDep, db: DbDep) -> None:
    RecommendationService(db).give_feedback(caller.user, listing_id, data.kind)


@router.delete(
    "/me/recommendations/feedback/{listing_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["recommendations"],
    summary="Take my feedback back",
)
def withdraw_feedback(listing_id: int, caller: CallerDep, db: DbDep) -> None:
    RecommendationService(db).withdraw_feedback(caller.user, listing_id)


@router.delete(
    "/me/recommendations/history",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["recommendations"],
    summary="Forget what I saw, searched and said about recommendations",
)
def forget(caller: CallerDep, db: DbDep) -> None:
    RecommendationService(db).forget(caller.id)
    db.commit()


# ---- Drafts ----
@router.get("/me/drafts", response_model=list[DraftRead], tags=["drafts"], summary="My unfinished listings")
def drafts(caller: CallerDep, db: DbDep) -> list[DraftRead]:
    return DraftService(db).of(caller.id)


@router.put(
    "/me/drafts/{draft_id}",
    response_model=DraftRead,
    tags=["drafts"],
    summary="Save a draft; anything may be missing",
    description="The newer version wins: an older `edited_at` than the stored one changes nothing and returns what is stored.",
    responses={409: {"model": ErrorBody, "description": "too_many_drafts"}},
)
def save_draft(draft_id: DraftId, data: DraftWrite, caller: CallerDep, db: DbDep) -> DraftRead:
    return DraftService(db).save(caller.id, draft_id, data)


@router.delete("/me/drafts/{draft_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["drafts"], summary="Delete a draft")
def delete_draft(draft_id: DraftId, caller: CallerDep, db: DbDep) -> None:
    DraftService(db).delete(caller.id, draft_id)
