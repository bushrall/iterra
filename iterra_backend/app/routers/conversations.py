"""HTTP routes of the chat and of the deals made in it.

Every route needs a signed-in participant; for anyone else the conversation,
offer, reservation or meeting answers 404. Every action returns the updated
conversation, so the app never has to guess the new state.
"""

from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query, status

from app.core.deps import CallerDep, DbDep, MemberDep, SettingsDep
from app.schemas.common import ErrorBody
from app.schemas.conversation import (
    ConversationCreate,
    ConversationRead,
    ConversationSnapshot,
    InboxState,
    MessageCreate,
    MessageEdit,
    ReadUpTo,
)
from app.schemas.deal import HandoverCode, HandoverConfirm, MeetingCreate, OfferCreate, ReservationCreate, ReviewCreate, ReviewRead
from app.services.conversation_service import ConversationService
from app.services.deal_service import DealService

_ERRORS = {
    401: {"model": ErrorBody},
    403: {"model": ErrorBody, "description": "The caller may not do this"},
    404: {"model": ErrorBody, "description": "Unknown, or not the caller's"},
    409: {"model": ErrorBody, "description": "The state of the deal does not allow it"},
}

router = APIRouter(tags=["chat and deals"], responses=_ERRORS)


def get_chat(db: DbDep, settings: SettingsDep) -> ConversationService:
    return ConversationService(db, image_url_prefix=settings.cloudinary_url_prefix)


def get_deals(db: DbDep) -> DealService:
    return DealService(db)


ChatDep = Annotated[ConversationService, Depends(get_chat)]
DealsDep = Annotated[DealService, Depends(get_deals)]


# ---- Conversations ----
@router.get("/conversations", response_model=list[ConversationRead], summary="My conversations, latest first")
def inbox(caller: CallerDep, chat: ChatDep) -> list[ConversationRead]:
    return chat.inbox(caller.id)


@router.post("/conversations", response_model=ConversationSnapshot, summary="Open my conversation about an item")
def open_conversation(data: ConversationCreate, caller: MemberDep, chat: ChatDep) -> ConversationSnapshot:
    return chat.open(caller.user, data.listing_id)


@router.get("/conversations/{conversation_id}", response_model=ConversationSnapshot, summary="A conversation and its messages")
def read_conversation(
    conversation_id: int,
    caller: CallerDep,
    chat: ChatDep,
    after_id: Annotated[int | None, Query(ge=0, description="Only messages newer than this one.")] = None,
    before_id: Annotated[int | None, Query(ge=1, description="Older messages, before this one.")] = None,
    after_revision: Annotated[
        int | None, Query(ge=0, description="Also what was edited or deleted since this revision, in `changed`.")
    ] = None,
) -> ConversationSnapshot:
    return chat.snapshot(
        conversation_id, caller.id, after_id=after_id, before_id=before_id, after_revision=after_revision
    )


@router.patch("/conversations/{conversation_id}/state", response_model=ConversationRead, summary="Pin or flag it, for me only")
def organise(conversation_id: int, data: InboxState, caller: CallerDep, chat: ChatDep) -> ConversationRead:
    return chat.organise(caller.id, conversation_id, pinned=data.pinned, flagged=data.flagged)


@router.delete(
    "/conversations/{conversation_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete the conversation from my inbox only",
    responses={409: {"model": ErrorBody, "description": "reservation_open"}},
)
def delete_conversation(conversation_id: int, caller: CallerDep, chat: ChatDep) -> None:
    chat.delete_for(caller.id, conversation_id)


@router.post("/conversations/{conversation_id}/messages", response_model=ConversationSnapshot, status_code=status.HTTP_201_CREATED, summary="Send a text or a photo")
def send_message(conversation_id: int, data: MessageCreate, caller: MemberDep, chat: ChatDep) -> ConversationSnapshot:
    return chat.send(caller.user, conversation_id, text=data.text, image_url=data.image_url, client_id=data.client_id)


@router.post("/conversations/{conversation_id}/read", status_code=status.HTTP_204_NO_CONTENT, summary="Mark messages as read")
def mark_read(conversation_id: int, data: ReadUpTo, caller: CallerDep, chat: ChatDep) -> None:
    chat.mark_read(caller.id, conversation_id, data.message_id)


@router.patch(
    "/messages/{message_id}",
    response_model=ConversationSnapshot,
    summary="Edit a text I sent",
    responses={409: {"model": ErrorBody, "description": "edit_too_late or message_deleted"}},
)
def edit_message(message_id: int, data: MessageEdit, caller: MemberDep, chat: ChatDep) -> ConversationSnapshot:
    return chat.edit(caller.user, message_id, data.text)


@router.delete(
    "/messages/{message_id}",
    response_model=ConversationSnapshot,
    summary="Delete a message for me, or one I sent for everyone",
    responses={409: {"model": ErrorBody, "description": "delete_too_late"}},
)
def delete_message(
    message_id: int, caller: CallerDep, chat: ChatDep, scope: Annotated[Literal["me", "everyone"], Query(alias="for")] = "me"
) -> ConversationSnapshot:
    return chat.delete_message(caller.user, message_id, for_everyone=scope == "everyone")


# ---- Offers ----
@router.post("/conversations/{conversation_id}/offers", response_model=ConversationSnapshot, status_code=status.HTTP_201_CREATED, summary="Make an offer")
def make_offer(conversation_id: int, data: OfferCreate, caller: MemberDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.make_offer(caller.user, conversation_id, data.amount, data.client_id)


@router.post("/offers/{offer_id}/counter", response_model=ConversationSnapshot, status_code=status.HTTP_201_CREATED, summary="Answer with another amount")
def counter_offer(offer_id: int, data: OfferCreate, caller: MemberDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.counter_offer(caller.user, offer_id, data.amount, data.client_id)


@router.post("/offers/{offer_id}/accept", response_model=ConversationSnapshot, summary="Accept an offer or counteroffer")
def accept_offer(offer_id: int, caller: MemberDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.accept_offer(caller.user, offer_id)


@router.post("/offers/{offer_id}/decline", response_model=ConversationSnapshot, summary="Decline an offer or counteroffer")
def decline_offer(offer_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.decline_offer(caller.user, offer_id)


@router.post("/offers/{offer_id}/withdraw", response_model=ConversationSnapshot, summary="Withdraw my offer")
def withdraw_offer(offer_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.withdraw_offer(caller.user, offer_id)


# ---- Reservation and meeting ----
@router.post("/conversations/{conversation_id}/reservation", response_model=ConversationSnapshot, status_code=status.HTTP_201_CREATED, summary="Ask to reserve the item (buyer); the seller then accepts or rejects")
def reserve(
    conversation_id: int, caller: MemberDep, deals: DealsDep, data: ReservationCreate | None = None
) -> ConversationSnapshot:
    data = data or ReservationCreate()
    return deals.reserve(caller.user, conversation_id, data.quantity, data.variant_id)


@router.post("/reservations/{reservation_id}/accept", response_model=ConversationSnapshot, summary="Accept a reservation request (seller)")
def accept_reservation(reservation_id: int, caller: MemberDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.accept_reservation(caller.user, reservation_id)


@router.post("/reservations/{reservation_id}/reject", response_model=ConversationSnapshot, summary="Reject a reservation request (seller)")
def reject_reservation(reservation_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.reject_reservation(caller.user, reservation_id)


@router.post("/reservations/{reservation_id}/cancel", response_model=ConversationSnapshot, summary="Withdraw my request, or cancel a confirmed reservation")
def cancel_reservation(reservation_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.cancel_reservation(caller.user, reservation_id)


@router.post("/reservations/{reservation_id}/meetings", response_model=ConversationSnapshot, status_code=status.HTTP_201_CREATED, summary="Suggest where and when to meet")
def suggest_meeting(reservation_id: int, data: MeetingCreate, caller: MemberDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.suggest_meeting(caller.user, reservation_id, data.place, data.starts_at)


@router.post("/meetings/{meeting_id}/agree", response_model=ConversationSnapshot, summary="Agree to a meeting")
def agree_meeting(meeting_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.answer_meeting(caller.user, meeting_id, agree=True)


@router.post("/meetings/{meeting_id}/decline", response_model=ConversationSnapshot, summary="Decline a meeting")
def decline_meeting(meeting_id: int, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.answer_meeting(caller.user, meeting_id, agree=False)


# ---- Handover and review ----
@router.post("/reservations/{reservation_id}/handover-code", response_model=HandoverCode, status_code=status.HTTP_201_CREATED, summary="Get a one-time code to show")
def issue_code(reservation_id: int, caller: CallerDep, deals: DealsDep) -> HandoverCode:
    return deals.issue_code(caller.user, reservation_id)


@router.post(
    "/reservations/{reservation_id}/handover-confirm",
    response_model=ConversationSnapshot,
    summary="Confirm the handover with the other person's code",
    responses={422: {"model": ErrorBody, "description": "wrong_code, with `attempts_left`"}},
)
def confirm_code(reservation_id: int, data: HandoverConfirm, caller: CallerDep, deals: DealsDep) -> ConversationSnapshot:
    return deals.confirm_code(caller.user, reservation_id, data.code)


@router.post("/handovers/{handover_id}/review", response_model=ReviewRead, status_code=status.HTTP_201_CREATED, summary="Review the other person")
def review(handover_id: int, data: ReviewCreate, caller: CallerDep, deals: DealsDep) -> ReviewRead:
    return deals.review(caller.user, handover_id, data.rating, data.comment)
