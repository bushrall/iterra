"""Database engine, session factory and table creation.

Two configurations, chosen by the database URL (see app.core.config):

- SQLite (local development, the default): one file, tables created at
  start-up with create_all() exactly as before.
- PostgreSQL (deployment, e.g. Supabase): set `DATABASE_URL`. The schema
  comes from the Alembic migrations in migrations/ (`alembic upgrade head`),
  not from create_all().
"""

import json
from collections.abc import Iterator
from functools import partial
from pathlib import Path

from sqlalchemy import Engine, create_engine, event, inspect, text
from sqlalchemy.engine import URL, make_url
from sqlalchemy.exc import ArgumentError
from sqlalchemy.schema import CreateColumn
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.core.config import BACKEND_DIR, Settings, get_settings


class Base(DeclarativeBase):
    """Base class of every ORM model."""


class DatabaseConfigError(ValueError):
    """The database URL is unusable. The message never contains the URL
    itself, which may hold a password."""


# Hosts of a database on this computer: no TLS is forced for them.
_LOCAL_HOSTS = frozenset({"localhost", "127.0.0.1", "::1"})

# JSON columns (image_refs, attributes) are written as real UTF-8 text, so
# Arabic labels are stored as "المقاس" and not as "ال...". Reading
# back gives the same values either way: rows written before this change
# (with \u escapes) are still read correctly.
_json_serializer = partial(json.dumps, ensure_ascii=False)


def normalize_database_url(raw: str) -> URL:
    """Parses a database URL and returns the URL SQLAlchemy should use.

    - `postgres://` and `postgresql://` (the forms Supabase, Render and
      Heroku print) use the psycopg 3 driver: `postgresql+psycopg://`.
    - A remote PostgreSQL server gets `sslmode=require` unless the URL
      already chooses an sslmode (Supabase accepts TLS connections).
    - A relative SQLite path is resolved from iterra_backend/, so the server
      finds the same file whatever directory it is started from.

    Raises DatabaseConfigError (without echoing the URL) if it cannot be parsed.
    """
    text = (raw or "").strip()
    if not text:
        raise DatabaseConfigError("The database URL is empty. Set DATABASE_URL (or ITERRA_DATABASE_URL).")
    try:
        url = make_url(text)
    except (ArgumentError, ValueError):
        # SQLAlchemy's own message repeats the whole string, password
        # included: replace it.
        raise DatabaseConfigError(
            "DATABASE_URL is not a valid database URL. Expected postgresql://USER:PASSWORD@HOST:PORT/DBNAME "
            "(special characters in the password must be percent-encoded)."
        ) from None

    backend = url.get_backend_name()
    if backend in ("postgres", "postgresql"):
        if url.drivername in ("postgres", "postgresql"):
            url = url.set(drivername="postgresql+psycopg")
        if not url.host:
            raise DatabaseConfigError("DATABASE_URL has no host name.")
        if url.host not in _LOCAL_HOSTS and "sslmode" not in url.query:
            url = url.update_query_dict({"sslmode": "require"})
    elif backend == "sqlite":
        path = url.database
        if path and path != ":memory:" and not path.startswith("file:") and not Path(path).is_absolute():
            url = url.set(database=str((BACKEND_DIR / path).resolve()))
    return url


def describe_database(url: URL) -> str:
    """A log-safe description: kind, host, port and name, never the user
    name or password."""
    if url.get_backend_name() == "sqlite":
        return f"SQLite ({url.database or 'in memory'})"
    return f"{url.get_backend_name()} on {url.host}:{url.port or 'default port'}/{url.database or ''}"


def is_sqlite(url: URL) -> bool:
    return url.get_backend_name() == "sqlite"


def create_db_engine(url: str | URL, echo: bool = False, settings: Settings | None = None) -> Engine:
    """Creates an engine. For a file-based SQLite URL the parent folder is created.

    A PostgreSQL engine keeps a small pool of connections, checks a pooled
    connection before using it (`pool_pre_ping`: the free pooler and Render
    both drop idle connections) and replaces it after a while. Prepared
    statements are turned off so the URL may point to either Supabase
    pooler mode (session mode, port 5432, or transaction mode, port 6543).
    """
    if isinstance(url, str):
        url = normalize_database_url(url)
    connect_args: dict = {}
    if is_sqlite(url):
        # FastAPI may serve one request on several threads.
        connect_args["check_same_thread"] = False
        path = url.database
        if path and path != ":memory:":
            Path(path).parent.mkdir(parents=True, exist_ok=True)
        engine = create_engine(url, echo=echo, connect_args=connect_args, json_serializer=_json_serializer)

        @event.listens_for(engine, "connect")
        def _enable_foreign_keys(dbapi_connection, _record):  # pragma: no cover - trivial
            cursor = dbapi_connection.cursor()
            cursor.execute("PRAGMA foreign_keys=ON")
            cursor.close()

        return engine

    settings = settings or get_settings()
    if url.drivername == "postgresql+psycopg":
        # None = never prepare statements (required by a transaction-mode
        # pooler; harmless otherwise). connect_timeout: fail fast with a
        # clear error instead of hanging a request.
        connect_args.update(prepare_threshold=None, connect_timeout=10)
    return create_engine(
        url,
        echo=echo,
        connect_args=connect_args,
        json_serializer=_json_serializer,
        pool_size=settings.database_pool_size,
        max_overflow=settings.database_max_overflow,
        pool_recycle=settings.database_pool_recycle_seconds,
        pool_pre_ping=True,
        pool_timeout=15,
    )


_settings = get_settings()
database_url = normalize_database_url(_settings.database_url)
engine = create_db_engine(database_url, _settings.database_echo, _settings)
SessionLocal = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


def should_auto_create_tables(settings: Settings, url: URL) -> bool:
    """create_all() at start-up: on for SQLite unless turned off, off for a
    server database unless turned on (its schema comes from Alembic)."""
    if settings.auto_create_tables is not None:
        return settings.auto_create_tables
    return is_sqlite(url)


def check_production_database(settings: Settings, url: URL) -> None:
    """Refuses to start a deployed server (ITERRA_REQUIRE_EXTERNAL_DATABASE=true)
    on SQLite: a free Render instance has no persistent disk, so every
    listing would vanish at the next restart."""
    if settings.require_external_database and is_sqlite(url):
        raise DatabaseConfigError(
            "ITERRA_REQUIRE_EXTERNAL_DATABASE is true but no PostgreSQL DATABASE_URL is set: "
            "refusing to store data in a local SQLite file on this server."
        )


# Indexes of older versions that no longer hold.
_RETIRED_INDEXES = {"uq_reservations_one_active"}


def _add_missing_columns(target: Engine) -> None:
    """create_all() never alters a table that exists: gives the tables of an
    older local SQLite file the columns and indexes added to the models since.
    Every such column is nullable or has a default, so no row changes."""
    inspector = inspect(target)
    existing = set(inspector.get_table_names())
    with target.begin() as conn:
        for table in Base.metadata.sorted_tables:
            if table.name not in existing:
                continue
            present = {c["name"] for c in inspector.get_columns(table.name)}
            for column in table.columns:
                if column.name in present:
                    continue
                ddl = f"ALTER TABLE {table.name} ADD COLUMN {CreateColumn(column).compile(dialect=target.dialect)}"
                for key in column.foreign_keys:
                    name = f"CONSTRAINT {key.constraint.name} " if key.constraint and key.constraint.name else ""
                    ddl += f" {name}REFERENCES {key.column.table.name} ({key.column.name})"
                conn.execute(text(ddl))
            indexes = {i["name"] for i in inspector.get_indexes(table.name)}
            for name in indexes & _RETIRED_INDEXES:
                conn.execute(text(f"DROP INDEX {name}"))
            for index in table.indexes:
                if index.name not in indexes:
                    index.create(conn)


def init_db(bind: Engine | None = None) -> None:
    """Creates the tables that do not exist yet (local SQLite and tests).
    A PostgreSQL database is created by the Alembic migrations instead."""
    import app.models  # noqa: F401  (registers the models)

    target = bind or engine
    # First the missing tables: a new column may refer to one of them.
    Base.metadata.create_all(bind=target)
    if is_sqlite(target.url):
        _add_missing_columns(target)


def get_db() -> Iterator[Session]:
    """FastAPI dependency: one session per request, always closed."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
