"""Application settings, read from environment variables or a .env file."""

import json
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Literal

from pydantic import AliasChoices, Field, SecretStr, field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

# iterra_backend/ (the folder that holds app/). Relative SQLite paths and the
# .env file are resolved from here, so the server does not depend on the
# directory it is started from.
BACKEND_DIR = Path(__file__).resolve().parents[2]

DEFAULT_DATABASE_URL = "sqlite:///./data/iterra.db"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_prefix="ITERRA_",
        env_file=BACKEND_DIR / ".env",
        extra="ignore",
        populate_by_name=True,
    )

    app_name: str = "Iterra API"

    # ---- Database ---------------------------------------------------------
    # SQLAlchemy URL. Local development: the SQLite file below (default).
    # Deployment: `DATABASE_URL` (the name Render and most hosts use) or
    # `ITERRA_DATABASE_URL`, e.g. the Supabase pooler URL
    # `postgresql://USER:PASSWORD@HOST:5432/postgres`. `postgres://` and
    # `postgresql://` are both accepted (see app.database.normalize_database_url).
    # repr=False: the URL may hold a password and must never be printed.
    database_url: str = Field(
        default=DEFAULT_DATABASE_URL,
        validation_alias=AliasChoices("DATABASE_URL", "ITERRA_DATABASE_URL"),
        repr=False,
    )
    database_echo: bool = False
    # Connection pool of a server database (ignored for SQLite). Kept small:
    # the Supabase free pooler allows few clients, and one Render instance
    # serves a demo. Total connections = pool_size + max_overflow.
    database_pool_size: int = Field(default=3, ge=1, le=20)
    database_max_overflow: int = Field(default=2, ge=0, le=20)
    # Seconds after which an idle pooled connection is replaced (the pooler
    # or a network middlebox may close long-idle connections).
    database_pool_recycle_seconds: int = Field(default=300, ge=30)
    # Create missing tables at start-up with create_all(). None = automatic:
    # on for SQLite (local development, as before), off for PostgreSQL,
    # whose schema comes from the Alembic migrations (`alembic upgrade head`).
    auto_create_tables: bool | None = None
    # true on a deployed server: refuse to start on SQLite, whose file would
    # be lost on every restart of a free Render instance (no disk).
    require_external_database: bool = False

    # ---- Cloudinary (product photos) -------------------------------------
    # Credentials come only from the environment / .env on the server. They
    # are never sent to the app, logged or returned by the API. When any of
    # the three is missing, POST /uploads/images answers 503.
    cloudinary_cloud_name: str = ""
    cloudinary_api_key: str = ""
    cloudinary_api_secret: SecretStr = SecretStr("")
    # Folder (asset path prefix) of uploaded product photos in the account.
    cloudinary_folder: str = "iterra/listings"
    # Seconds before the call to Cloudinary is abandoned.
    cloudinary_timeout_seconds: float = Field(default=60, gt=0, le=600)

    # ---- Upload limits ----------------------------------------------------
    # Largest accepted image, in bytes (the app compresses photos first).
    upload_max_image_bytes: int = Field(default=5 * 1024 * 1024, ge=1024, le=20 * 1024 * 1024)
    # Most files accepted in one POST /uploads/images request.
    upload_max_files: int = Field(default=8, ge=1, le=8)
    # Simple per-client limit (by IP address): at most this many images
    # every `upload_rate_window_seconds`. 0 turns the limit off.
    upload_rate_limit: int = Field(default=60, ge=0)
    upload_rate_window_seconds: int = Field(default=600, ge=1)

    # ---- Accounts ----------------------------------------------------------
    # Registrations and logins accepted from one address per window. Kept
    # generous: a whole classroom may share one address. 0 turns it off.
    auth_rate_limit: int = Field(default=60, ge=0)
    auth_rate_window_seconds: int = Field(default=600, ge=1)

    # Email address of the owner of the marketplace, who decides everything.
    # Empty: the first address of the list below. An address counts only once
    # its owner has verified it.
    owner_email: str = Field(default="", repr=False)
    # Email addresses of the moderators, separated by commas. They handle the
    # reports, but cannot suspend or close an account, answer an appeal or read
    # the whole history. Both empty: nobody can moderate.
    moderator_emails: str = Field(default="", repr=False)

    # ---- Email (verification and password reset codes) ----------------------
    # `brevo`: Brevo's HTTPS API (works on Render's free plan, which blocks the
    # SMTP ports). `smtp`: any SMTP server. Empty: no email is sent, new
    # accounts are not asked to verify and "forgot password" answers 503.
    email_provider: Literal["", "brevo", "smtp"] = ""
    # The address the emails come from, verified with the provider.
    email_from: str = ""
    email_from_name: str = "Iterra"
    brevo_api_key: SecretStr = SecretStr("")
    smtp_host: str = ""
    smtp_port: int = Field(default=587, ge=1, le=65535)
    smtp_username: str = ""
    smtp_password: SecretStr = SecretStr("")
    # New accounts must verify their address before they publish, write or
    # reserve. Applies only when email is configured.
    require_verified_email: bool = True

    # ---- Google sign-in ------------------------------------------------------
    # OAuth client id(s) of type "Web application", separated by commas: the
    # audience of the ID tokens the app sends. Not a secret. Empty: turned off.
    google_client_ids: str = ""

    # ---- Chat rules ----------------------------------------------------------
    # How long a message can be edited, and deleted for everyone, after it was
    # sent. 0: no limit.
    message_edit_minutes: int = Field(default=60, ge=0)
    message_delete_minutes: int = Field(default=24 * 60, ge=0)

    # ---- Stock ---------------------------------------------------------------
    # From two units up to this many, buyers read "only a few left".
    few_left_max: int = Field(default=5, ge=1)

    # ---- Recommendations -----------------------------------------------------
    # Changes some weights, as JSON: {"near": 1.2, "fresh": 0.4}. The names and
    # the usual values are in recommendation_service.py and similarity.py.
    recommendation_weights: Annotated[dict[str, float], NoDecode] = Field(default_factory=dict)
    similarity_weights: Annotated[dict[str, float], NoDecode] = Field(default_factory=dict)
    # "People who liked this" is used only for what this many different people
    # did, and only once this many people did something at all.
    recommendation_min_people: int = Field(default=3, ge=2)
    recommendation_min_community: int = Field(default=10, ge=2)

    @field_validator("recommendation_weights", "similarity_weights", mode="before")
    @classmethod
    def _read_weights(cls, value: object) -> object:
        """A variable left empty on the host changes nothing."""
        return (json.loads(value) if value.strip() else {}) if isinstance(value, str) else value

    # ---- Push notifications (Firebase Cloud Messaging) ---------------------
    # The service account that may send messages: either the JSON itself or the
    # path of a secret file. Server only: it must never reach the app or Git.
    # Without it, notifications still appear inside the app.
    firebase_service_account_json: SecretStr = SecretStr("")
    firebase_service_account_file: str = ""

    # ---- Background work ----------------------------------------------------
    # Expiry of offers and reservations, push delivery, clean-up.
    background_worker: bool = True
    worker_interval_seconds: float = Field(default=60, gt=0)
    # Days after which an uploaded photo nothing uses is deleted. 0 = never.
    unused_photo_days: int = Field(default=30, ge=0)

    # ---- Browser clients ----------------------------------------------------
    # Origins allowed to call the API from a web page, separated by commas.
    # Empty: none. The mobile app does not need it.
    cors_origins: str = ""

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def email_configured(self) -> bool:
        if not self.email_from.strip():
            return False
        if self.email_provider == "brevo":
            return bool(self.brevo_api_key.get_secret_value().strip())
        return self.email_provider == "smtp" and bool(self.smtp_host.strip())

    @property
    def google_client_id_list(self) -> list[str]:
        return [c.strip() for c in self.google_client_ids.split(",") if c.strip()]

    @property
    def moderator_email_list(self) -> list[str]:
        """The owner first, then the moderators."""
        everyone = [self.owner_email, *self.moderator_emails.split(",")]
        return list(dict.fromkeys(e.strip().lower() for e in everyone if e.strip()))

    @property
    def owner_address(self) -> str | None:
        return next(iter(self.moderator_email_list), None)

    @property
    def cloudinary_configured(self) -> bool:
        return bool(
            self.cloudinary_cloud_name.strip()
            and self.cloudinary_api_key.strip()
            and self.cloudinary_api_secret.get_secret_value().strip()
        )

    @property
    def cloudinary_url_prefix(self) -> str | None:
        """Start of every secure URL of an image uploaded to this account."""
        if not self.cloudinary_configured:
            return None
        return f"https://res.cloudinary.com/{self.cloudinary_cloud_name.strip()}/image/upload/"


@lru_cache
def get_settings() -> Settings:
    return Settings()
