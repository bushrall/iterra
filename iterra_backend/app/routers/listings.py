"""HTTP routes of the listing resource."""

import re
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Header, HTTPException, Query, Response, status

from app.core.deps import CallerDep, DbDep, MemberDep, SettingsDep, ViewerDep
from app.core.reference import ItemCondition
from app.repositories.listing_repository import ListingFilter, ListingRepository
from app.schemas.common import ErrorBody
from app.schemas.listing import ListingCreate, ListingPage, ListingRead, ListingUpdate, StockChange, StockRead, VariantCreate
from app.services.listing_service import ListingRejected, ListingService

router = APIRouter(prefix="/listings", tags=["listings"])

_KEY_PATTERN = re.compile(r"^[A-Za-z0-9_-]{8,64}$")


def get_listing_service(db: DbDep, settings: SettingsDep) -> ListingService:
    return ListingService(ListingRepository(db), image_url_prefix=settings.cloudinary_url_prefix)


ServiceDep = Annotated[ListingService, Depends(get_listing_service)]


@router.get("", response_model=ListingPage, summary="Search the items for sale, newest first by default")
def list_listings(
    service: ServiceDep,
    viewer: ViewerDep,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
    q: Annotated[str, Query(max_length=100, description="Words of the title or description.")] = "",
    category_id: Annotated[list[str] | None, Query(description="Repeat for several.")] = None,
    wilaya_id: Annotated[list[str] | None, Query(description="Repeat for several.")] = None,
    condition: Annotated[list[ItemCondition] | None, Query(description="Repeat for several.")] = None,
    min_price: Annotated[int | None, Query(ge=0)] = None,
    max_price: Annotated[int | None, Query(ge=0)] = None,
    section: Annotated[str | None, Query(max_length=120, description="English name of a section, e.g. Laptops.")] = None,
    sort: Literal["newest", "price_low", "price_high"] = "newest",
) -> ListingPage:
    return service.list_listings(
        ListingFilter(
            text=q,
            category_ids=tuple(category_id or ()),
            wilaya_ids=tuple(wilaya_id or ()),
            conditions=tuple(c.value for c in condition or ()),
            min_price=min_price,
            max_price=max_price,
            section=section,
            sort=sort,
            viewer_id=viewer,
        ),
        limit=limit,
        offset=offset,
    )


@router.get("/{listing_id}", response_model=ListingRead, summary="One listing", responses={404: {"model": ErrorBody}})
def read_listing(listing_id: int, service: ServiceDep, viewer: ViewerDep) -> ListingRead:
    return service.read(listing_id, viewer)


@router.patch(
    "/{listing_id}",
    response_model=ListingRead,
    summary="Change my listing",
    responses={404: {"model": ErrorBody}, 409: {"model": ErrorBody, "description": "Reserved or sold"}},
)
def update_listing(listing_id: int, data: ListingUpdate, caller: MemberDep, service: ServiceDep) -> ListingRead:
    return service.update(listing_id, caller.id, data)


@router.get(
    "/{listing_id}/stock",
    response_model=StockRead,
    summary="The stock of my listing and its history",
    responses={404: {"model": ErrorBody}},
)
def read_stock(listing_id: int, caller: CallerDep, service: ServiceDep) -> StockRead:
    return service.stock(listing_id, caller.id)


@router.put(
    "/{listing_id}/stock",
    response_model=StockRead,
    summary="Say how many units of my listing are left",
    description="Works on a sold-out listing too: with new units it is for sale again. Zero makes it sold out.",
    responses={
        404: {"model": ErrorBody},
        409: {"model": ErrorBody, "description": "stock_changed, with `available`: somebody was faster"},
    },
)
def change_stock(listing_id: int, data: StockChange, caller: MemberDep, service: ServiceDep) -> StockRead:
    return service.change_stock(listing_id, caller.id, data)


@router.post(
    "/{listing_id}/variants",
    response_model=StockRead,
    status_code=status.HTTP_201_CREATED,
    summary="Add a size or a color to my listing",
    responses={404: {"model": ErrorBody}, 409: {"model": ErrorBody, "description": "variant_exists or no_variants"}},
)
def add_variant(listing_id: int, data: VariantCreate, caller: MemberDep, service: ServiceDep) -> StockRead:
    return service.add_variant(listing_id, caller.id, data)


@router.delete(
    "/{listing_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Take my listing down",
    responses={404: {"model": ErrorBody}, 409: {"model": ErrorBody, "description": "Reserved or sold"}},
)
def remove_listing(listing_id: int, caller: CallerDep, service: ServiceDep) -> None:
    service.remove(listing_id, caller.id)


@router.post(
    "",
    response_model=ListingRead,
    status_code=status.HTTP_201_CREATED,
    summary="Publish a listing",
    description=(
        "Optional `Idempotency-Key` header (8 to 64 letters, digits, '-' or '_'): sending the same key "
        "again returns the listing stored the first time (header `Idempotent-Replayed: true`) instead "
        "of creating a duplicate. The app sends one key per draft so a retry after a lost answer is safe."
    ),
    responses={
        401: {"model": ErrorBody, "description": "Not signed in"},
        403: {"model": ErrorBody, "description": "email_not_verified or account_restricted"},
        422: {"description": "Invalid listing data"},
        503: {"description": "Database unavailable"},
    },
)
def publish_listing(
    data: ListingCreate,
    caller: MemberDep,
    service: ServiceDep,
    response: Response,
    idempotency_key: Annotated[str | None, Header(alias="Idempotency-Key")] = None,
) -> ListingRead:
    if idempotency_key is not None and not _KEY_PATTERN.fullmatch(idempotency_key):
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            [{"loc": ["header", "Idempotency-Key"], "msg": "must be 8 to 64 letters, digits, '-' or '_'", "type": "value_error"}],
        )
    try:
        if idempotency_key is None:
            created, is_new = service.publish(data, caller.id), True
        else:
            created, is_new = service.publish_once(data, caller.id, publish_key=idempotency_key)
    except ListingRejected as e:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_CONTENT,
            [{"loc": ["body", e.field], "msg": e.message, "type": "value_error"}],
        ) from None
    response.headers["Location"] = f"/listings/{created.id}"
    if not is_new:
        response.headers["Idempotent-Replayed"] = "true"
    return created
