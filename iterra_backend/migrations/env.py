"""Alembic environment of the Iterra backend.

The database URL comes from the application settings (DATABASE_URL or
ITERRA_DATABASE_URL, else the local SQLite file), normalised exactly like the
server does it (app.database.normalize_database_url). Nothing secret is read
from alembic.ini, and the URL is never printed.

Tests may pass an open connection in `config.attributes["connection"]`.
"""

from logging.config import fileConfig

from alembic import context
from app.core.config import get_settings
from app.database import Base, create_db_engine, describe_database, is_sqlite, normalize_database_url
import app.models  # noqa: F401  (registers the models)

config = context.config
if config.config_file_name is not None and config.attributes.get("configure_logger", True):
    fileConfig(config.config_file_name, disable_existing_loggers=False)

target_metadata = Base.metadata


def _url():
    override = config.attributes.get("database_url")
    return normalize_database_url(override or get_settings().database_url)


def run_migrations_offline() -> None:
    """`alembic upgrade head --sql`: prints the SQL instead of running it."""
    url = _url()
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        render_as_batch=is_sqlite(url),
    )
    with context.begin_transaction():
        context.run_migrations()


def _run(connection) -> None:
    context.configure(
        connection=connection,
        target_metadata=target_metadata,
        # SQLite cannot ALTER most things: later migrations use batch mode there.
        render_as_batch=connection.dialect.name == "sqlite",
        compare_type=True,
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    connection = config.attributes.get("connection")
    if connection is not None:
        _run(connection)
        return
    url = _url()
    print(f"Migrating {describe_database(url)}")
    engine = create_db_engine(url)
    try:
        with engine.connect() as connection:
            _run(connection)
    finally:
        engine.dispose()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
