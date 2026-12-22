"""HTTP routes of my account and of public profiles."""

from typing import Annotated

from fastapi import APIRouter, Query, status

from app.core.deps import CallerDep, DbDep, SettingsDep, UserServiceDep
from app.schemas.deal import HandoverRead, ReservationRead, ReviewRead
from app.schemas.listing import ListingPage, ListingRead
from app.schemas.notification import DeviceRegistration, NotificationPage, NotificationsRead
from app.schemas.social import ReportCreate, ReportRead
from app.schemas.user import AccountDeletion, Me, ProfileUpdate, PublicProfile, PublicUser
from app.services.account_service import AccountService
from app.services.deal_service import DealService
from app.services.listing_service import ListingService
from app.services.notification_service import NotificationService
from app.services.report_service import ReportService
from app.repositories.listing_repository import ListingRepository

me = APIRouter(prefix="/me", tags=["my account"])
users_router = APIRouter(prefix="/users", tags=["profiles"])


# ---- Profile ----
@me.get("", response_model=Me, summary="My account, with the private fields")
def read_me(caller: CallerDep, users: UserServiceDep) -> Me:
    return users.me(caller.user)


@me.patch("", response_model=Me, summary="Change my profile or preferences")
def update_me(data: ProfileUpdate, caller: CallerDep, users: UserServiceDep) -> Me:
    return users.update_profile(caller.user, data)


@me.post("/delete", status_code=status.HTTP_204_NO_CONTENT, summary="Close my account (needs the password)")
def delete_me(data: AccountDeletion, caller: CallerDep, db: DbDep, settings: SettingsDep) -> None:
    AccountService(db, image_url_prefix=settings.cloudinary_url_prefix).close(caller.user, data.password)


# ---- What I own ----
@me.get("/listings", response_model=list[ListingRead], summary="Everything I published, sold items included")
def my_listings(caller: CallerDep, db: DbDep) -> list[ListingRead]:
    return ListingService(ListingRepository(db)).of_owner(caller.id, statuses=("active", "reserved", "sold"))


@me.get("/reservations", response_model=list[ReservationRead], summary="My reservations as a buyer, newest first")
def my_reservations(caller: CallerDep, db: DbDep) -> list[ReservationRead]:
    return DealService(db).reservations_of(caller.id)


@me.get("/handovers", response_model=list[HandoverRead], summary="My completed sales and purchases, newest first")
def my_handovers(caller: CallerDep, db: DbDep) -> list[HandoverRead]:
    return DealService(db).handovers_of(caller.id)


# ---- Favourites ----
@me.get("/favourites", response_model=list[ListingRead], summary="Items I saved, newest first")
def my_favourites(caller: CallerDep, db: DbDep) -> list[ListingRead]:
    return ListingService(ListingRepository(db)).favourites(caller.id)


@me.put("/favourites/{listing_id}", status_code=status.HTTP_204_NO_CONTENT, summary="Save an item")
def add_favourite(listing_id: int, caller: CallerDep, db: DbDep) -> None:
    ListingService(ListingRepository(db)).add_favourite(caller.id, listing_id)


@me.delete("/favourites/{listing_id}", status_code=status.HTTP_204_NO_CONTENT, summary="Stop saving an item")
def remove_favourite(listing_id: int, caller: CallerDep, db: DbDep) -> None:
    ListingService(ListingRepository(db)).remove_favourite(caller.id, listing_id)


# ---- Blocks and reports ----
@me.get("/blocks", response_model=list[PublicUser], summary="People I blocked")
def my_blocks(caller: CallerDep, users: UserServiceDep) -> list[PublicUser]:
    return users.blocked(caller.user)


@me.put("/blocks/{user_id}", status_code=status.HTTP_204_NO_CONTENT, summary="Block somebody")
def block(user_id: int, caller: CallerDep, users: UserServiceDep) -> None:
    users.block(caller.user, user_id)


@me.delete("/blocks/{user_id}", status_code=status.HTTP_204_NO_CONTENT, summary="Unblock somebody")
def unblock(user_id: int, caller: CallerDep, users: UserServiceDep) -> None:
    users.unblock(caller.user, user_id)


@me.get("/reports", response_model=list[ReportRead], summary="Reports I sent")
def my_reports(caller: CallerDep, db: DbDep) -> list[ReportRead]:
    return ReportService(db).of(caller.id)


@me.post("/reports", response_model=ReportRead, status_code=status.HTTP_201_CREATED, summary="Report a listing, a person or a handover")
def report(data: ReportCreate, caller: CallerDep, db: DbDep) -> ReportRead:
    return ReportService(db).create(caller.id, data)


# ---- Notifications ----
@me.get("/notifications", response_model=NotificationPage, summary="My notifications, newest first")
def my_notifications(
    caller: CallerDep,
    db: DbDep,
    before_id: Annotated[int | None, Query(ge=1)] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
) -> NotificationPage:
    return NotificationService(db).page(caller.id, before_id=before_id, limit=limit)


@me.post("/notifications/read", status_code=status.HTTP_204_NO_CONTENT, summary="Mark some or all as read")
def read_notifications(data: NotificationsRead, caller: CallerDep, db: DbDep) -> None:
    NotificationService(db).mark_read(caller.id, data.ids)


@me.put("/devices", status_code=status.HTTP_204_NO_CONTENT, summary="Receive push notifications on this phone")
def register_device(data: DeviceRegistration, caller: CallerDep, db: DbDep) -> None:
    NotificationService(db).register_device(caller.id, caller.session.id, data)


# ---- Public profiles ----
@users_router.get("/{user_id}", response_model=PublicProfile, summary="A public profile")
def read_profile(user_id: int, users: UserServiceDep) -> PublicProfile:
    return users.profile(user_id)


@users_router.get("/{user_id}/listings", response_model=ListingPage, summary="What somebody sells and sold")
def user_listings(user_id: int, users: UserServiceDep, db: DbDep) -> ListingPage:
    users.profile(user_id)  # 404 for an unknown or closed account
    items = ListingService(ListingRepository(db)).of_owner(user_id, statuses=("active", "reserved", "sold"))
    return ListingPage(items=items, count=len(items), total=len(items))


@users_router.get("/{user_id}/reviews", response_model=list[ReviewRead], summary="Verified reviews about somebody")
def user_reviews(user_id: int, users: UserServiceDep, db: DbDep) -> list[ReviewRead]:
    users.profile(user_id)
    return DealService(db).reviews_about(user_id)
