"""FastAPI application: routes, error handlers and start-up."""

import logging
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, status
from fastapi.exception_handlers import request_validation_exception_handler
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.core.config import get_settings
from app.core.deps import DbDep
from app.core.errors import ApiError
from app.database import (
    SessionLocal,
    check_production_database,
    database_url,
    describe_database,
    init_db,
    should_auto_create_tables,
)
from app.routers import admin, auth, conversations, discovery, listings, uploads, users
from app.services.worker import Worker

logger = logging.getLogger("iterra")


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    settings = get_settings()
    # Stops a deployed server from silently using a throw-away SQLite file.
    check_production_database(settings, database_url)
    # uvicorn's own logger, so the line shows in the Render log. Never the
    # user name or password.
    logging.getLogger("uvicorn.error").info("Database: %s", describe_database(database_url))
    if should_auto_create_tables(settings, database_url):
        # Local SQLite (as before). PostgreSQL: `alembic upgrade head` runs
        # before the server starts (see render.yaml).
        init_db()
    worker = Worker(SessionLocal, settings) if settings.background_worker else None
    if worker:
        worker.start()
    yield
    if worker:
        worker.stop()


def create_app() -> FastAPI:
    app = FastAPI(
        title=get_settings().app_name,
        version="1.0.0",
        description=(
            "Backend of Iterra: accounts, listings, chat, offers, reservations, handover, reviews and "
            "notifications, stored in SQLite (local) or PostgreSQL (deployment); photos on Cloudinary.\n\n"
            "Errors have a `detail` for developers and, for business rules, a stable `code`."
        ),
        lifespan=lifespan,
    )
    app.include_router(listings.router)
    app.include_router(discovery.router)
    app.include_router(uploads.router)
    app.include_router(auth.router)
    app.include_router(users.me)
    app.include_router(users.users_router)
    app.include_router(conversations.router)
    app.include_router(admin.router)

    origins = get_settings().cors_origin_list
    if origins:
        app.add_middleware(
            CORSMiddleware,
            allow_origins=origins,
            allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE"],
            allow_headers=["Authorization", "Content-Type", "Idempotency-Key"],
            expose_headers=["Idempotent-Replayed"],
        )

    @app.middleware("http")
    async def limit_upload_size(request: Request, call_next):
        # Refuse an oversized upload from its Content-Length, before the
        # multipart body is read. Exact per-file checks happen in the route.
        if request.method == "POST" and request.url.path == "/uploads/images":
            settings = get_settings()
            ceiling = settings.upload_max_files * settings.upload_max_image_bytes + 256 * 1024
            length = request.headers.get("content-length")
            if length is None or not length.isdigit():
                return JSONResponse(status_code=status.HTTP_411_LENGTH_REQUIRED, content={"detail": "Content-Length is required."})
            if int(length) > ceiling:
                return JSONResponse(
                    status_code=status.HTTP_413_CONTENT_TOO_LARGE, content={"detail": "The upload is too large."}
                )
        return await call_next(request)

    @app.get("/health", tags=["system"], summary="Liveness check")
    def health() -> dict[str, str]:
        return {"status": "ok"}

    @app.get("/health/ready", tags=["system"], summary="Readiness check: the database answers")
    def ready(db: DbDep) -> dict[str, str]:
        db.execute(text("SELECT 1"))
        return {"status": "ready"}

    @app.exception_handler(ApiError)
    async def business_error(_request: Request, exc: ApiError) -> JSONResponse:
        headers = {"WWW-Authenticate": "Bearer"} if exc.status_code == 401 else None
        return JSONResponse(
            status_code=exc.status_code, content={"detail": exc.detail, "code": exc.code, **exc.extra}, headers=headers
        )

    @app.exception_handler(RequestValidationError)
    async def invalid_request(request: Request, exc: RequestValidationError):
        # FastAPI repeats the refused value (`input`) in its answer. Not on the
        # account routes, where it may be a password.
        if request.url.path.startswith(("/auth", "/me")):
            exc = RequestValidationError([{k: v for k, v in e.items() if k != "input"} for e in exc.errors()])
        return await request_validation_exception_handler(request, exc)

    @app.exception_handler(SQLAlchemyError)
    async def database_error(_request: Request, exc: SQLAlchemyError) -> JSONResponse:
        # Details go to the server log only, never to the client.
        logger.exception("Database error", exc_info=exc)
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={"detail": "The database is unavailable. Try again later."},
        )

    return app


app = create_app()
