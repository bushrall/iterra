"""Database configuration: SQLite for local development, PostgreSQL (Supabase)
when DATABASE_URL is set. No test here opens a network connection."""

import sqlite3

import pytest
from sqlalchemy.engine import make_url

from app.core.config import BACKEND_DIR, DEFAULT_DATABASE_URL, Settings
from app.database import (
    DatabaseConfigError,
    check_production_database,
    create_db_engine,
    describe_database,
    normalize_database_url,
    should_auto_create_tables,
)

SECRET = "s3cr3t-Pa55"
SUPABASE_SESSION = f"postgresql://postgres.abcdefghijklmnop:{SECRET}@aws-0-eu-central-1.pooler.supabase.com:5432/postgres"


# ---- URL normalisation --------------------------------------------------


@pytest.mark.parametrize("scheme", ["postgres", "postgresql"])
def test_supabase_url_uses_psycopg_and_tls(scheme):
    url = normalize_database_url(SUPABASE_SESSION.replace("postgresql://", f"{scheme}://"))
    assert url.drivername == "postgresql+psycopg"
    assert url.host == "aws-0-eu-central-1.pooler.supabase.com"
    assert url.port == 5432
    assert url.database == "postgres"
    assert url.username == "postgres.abcdefghijklmnop"
    assert url.password == SECRET
    assert url.query["sslmode"] == "require"


def test_transaction_pooler_port_is_kept():
    url = normalize_database_url(SUPABASE_SESSION.replace(":5432/", ":6543/"))
    assert url.port == 6543
    assert url.drivername == "postgresql+psycopg"


def test_existing_sslmode_is_not_overridden():
    url = normalize_database_url(SUPABASE_SESSION + "?sslmode=verify-full")
    assert url.query["sslmode"] == "verify-full"


def test_local_postgres_gets_no_forced_tls():
    url = normalize_database_url("postgresql://u:p@127.0.0.1:5432/iterra")
    assert "sslmode" not in url.query


def test_explicit_driver_is_kept():
    url = normalize_database_url("postgresql+psycopg2://u:p@db.example.com/iterra")
    assert url.drivername == "postgresql+psycopg2"


def test_percent_encoded_password_is_decoded_once():
    url = normalize_database_url("postgresql://user:p%40ss%2Fw0rd@db.example.com:5432/postgres")
    assert url.password == "p@ss/w0rd"


def test_relative_sqlite_path_is_resolved_from_the_backend_folder():
    url = normalize_database_url(DEFAULT_DATABASE_URL)
    assert url.drivername == "sqlite"
    assert url.database == str((BACKEND_DIR / "data" / "iterra.db").resolve())


def test_absolute_and_memory_sqlite_urls_are_kept(tmp_path):
    absolute = tmp_path / "x.db"
    assert normalize_database_url(f"sqlite:///{absolute}").database == str(absolute)
    assert normalize_database_url("sqlite:///:memory:").database == ":memory:"


@pytest.mark.parametrize("bad", ["", "   ", f"not a url {SECRET}", f"postgresql://user:{SECRET}@/postgres"])
def test_bad_url_is_refused_without_echoing_it(bad):
    with pytest.raises(DatabaseConfigError) as info:
        normalize_database_url(bad)
    assert SECRET not in str(info.value)


def test_description_never_contains_credentials():
    text = describe_database(normalize_database_url(SUPABASE_SESSION))
    assert SECRET not in text
    assert "postgres.abcdefghijklmnop" not in text
    assert "pooler.supabase.com:5432" in text


# ---- Settings -------------------------------------------------------------


def _clear_db_env(monkeypatch):
    for name in ("DATABASE_URL", "ITERRA_DATABASE_URL"):
        monkeypatch.delenv(name, raising=False)


def test_default_is_the_local_sqlite_file(monkeypatch):
    _clear_db_env(monkeypatch)
    assert Settings(_env_file=None).database_url == DEFAULT_DATABASE_URL


def test_database_url_env_is_read(monkeypatch):
    _clear_db_env(monkeypatch)
    monkeypatch.setenv("DATABASE_URL", SUPABASE_SESSION)
    assert Settings(_env_file=None).database_url == SUPABASE_SESSION


def test_iterra_database_url_env_still_works(monkeypatch):
    _clear_db_env(monkeypatch)
    monkeypatch.setenv("ITERRA_DATABASE_URL", "sqlite:///./data/other.db")
    assert Settings(_env_file=None).database_url == "sqlite:///./data/other.db"


def test_database_url_wins_over_iterra_database_url(monkeypatch):
    _clear_db_env(monkeypatch)
    monkeypatch.setenv("ITERRA_DATABASE_URL", "sqlite:///./data/other.db")
    monkeypatch.setenv("DATABASE_URL", SUPABASE_SESSION)
    assert Settings(_env_file=None).database_url == SUPABASE_SESSION


def test_process_environment_wins_over_the_env_file(monkeypatch, tmp_path):
    """Precedence: a variable set in the process environment (Render's
    Environment page) beats the .env file; within one source DATABASE_URL
    beats ITERRA_DATABASE_URL."""
    _clear_db_env(monkeypatch)
    env_file = tmp_path / ".env"
    env_file.write_text("DATABASE_URL=postgresql://h/from_file\n", encoding="utf-8")
    monkeypatch.setenv("ITERRA_DATABASE_URL", "sqlite:///./data/from_env.db")
    assert Settings(_env_file=env_file).database_url == "sqlite:///./data/from_env.db"
    env_file.write_text("ITERRA_DATABASE_URL=sqlite:///a.db\nDATABASE_URL=postgresql://h/from_file\n", encoding="utf-8")
    monkeypatch.delenv("ITERRA_DATABASE_URL")
    assert Settings(_env_file=env_file).database_url == "postgresql://h/from_file"


def test_settings_repr_hides_the_database_password(monkeypatch):
    _clear_db_env(monkeypatch)
    monkeypatch.setenv("DATABASE_URL", SUPABASE_SESSION)
    monkeypatch.setenv("ITERRA_CLOUDINARY_API_SECRET", "cloud-secret-value")
    s = Settings(_env_file=None)
    assert SECRET not in repr(s)
    assert "cloud-secret-value" not in repr(s)


def test_tables_are_auto_created_for_sqlite_only():
    s = Settings(_env_file=None)
    assert should_auto_create_tables(s, normalize_database_url("sqlite:///:memory:")) is True
    assert should_auto_create_tables(s, normalize_database_url(SUPABASE_SESSION)) is False
    forced = Settings(_env_file=None, auto_create_tables=True)
    assert should_auto_create_tables(forced, normalize_database_url(SUPABASE_SESSION)) is True


def test_deployed_server_refuses_sqlite():
    deployed = Settings(_env_file=None, require_external_database=True)
    with pytest.raises(DatabaseConfigError):
        check_production_database(deployed, normalize_database_url(DEFAULT_DATABASE_URL))
    check_production_database(deployed, normalize_database_url(SUPABASE_SESSION))  # no error
    check_production_database(Settings(_env_file=None), normalize_database_url(DEFAULT_DATABASE_URL))


# ---- Engines ----------------------------------------------------------------


def test_postgres_engine_uses_a_small_checked_pool_without_connecting():
    pytest.importorskip("psycopg")
    s = Settings(_env_file=None, database_pool_size=2, database_max_overflow=1)
    engine = create_db_engine(SUPABASE_SESSION, settings=s)  # create_engine does not connect
    try:
        assert engine.dialect.name == "postgresql"
        assert engine.dialect.driver == "psycopg"
        assert engine.pool.size() == 2
        assert engine.pool._max_overflow == 1  # noqa: SLF001
        assert engine.pool._pre_ping is True  # noqa: SLF001
        assert engine.pool._recycle == s.database_pool_recycle_seconds  # noqa: SLF001
        assert SECRET not in repr(engine)
        assert SECRET not in str(engine.url)
        assert make_url(engine.url.render_as_string(hide_password=False)).password == SECRET
    finally:
        engine.dispose()


def test_postgres_engine_disables_prepared_statements_for_the_pooler(monkeypatch):
    import app.database as database

    seen: dict = {}

    def fake_create_engine(url, **kwargs):
        seen.update(url=url, **kwargs)
        return object()

    monkeypatch.setattr(database, "create_engine", fake_create_engine)
    create_db_engine(SUPABASE_SESSION.replace(":5432/", ":6543/"), settings=Settings(_env_file=None))
    assert seen["connect_args"]["prepare_threshold"] is None  # transaction-mode pooler safe
    assert seen["connect_args"]["connect_timeout"] == 10
    assert seen["pool_pre_ping"] is True
    assert seen["url"].port == 6543


def test_arabic_attributes_are_stored_as_utf8_text(client, db_path, valid_listing):
    assert client.post("/listings", json=valid_listing).status_code == 201
    raw = sqlite3.connect(db_path).execute("SELECT attributes FROM listings").fetchone()[0]
    assert "المقاس" in raw
    assert "\\u0627" not in raw
    # And it reads back unchanged through the API.
    item = client.get("/listings").json()["items"][0]
    assert item["attributes"][0]["label"]["ar"] == "المقاس"


def test_rows_written_with_escaped_unicode_still_read_back(client, db_path, valid_listing):
    """Listings stored before this change kept Arabic as \\uXXXX escapes."""
    assert client.post("/listings", json=valid_listing).status_code == 201
    con = sqlite3.connect(db_path)
    con.execute(
        "UPDATE listings SET attributes = ?",
        ('[{"label": {"en": "Size", "fr": "Taille", "ar": "\\u0627\\u0644\\u0645\\u0642\\u0627\\u0633"}, '
         '"value": {"en": "M", "fr": "M", "ar": "M"}}]',),
    )
    con.commit()
    con.close()
    item = client.get("/listings").json()["items"][0]
    assert item["attributes"][0]["label"]["ar"] == "المقاس"


@pytest.mark.parametrize("text, weights", [("", {}), (" ", {}), ("{}", {}), ('{"near": 1.2}', {"near": 1.2})])
def test_weights_left_empty_change_nothing(monkeypatch, text, weights):
    monkeypatch.setenv("ITERRA_RECOMMENDATION_WEIGHTS", text)
    monkeypatch.setenv("ITERRA_SIMILARITY_WEIGHTS", text)
    settings = Settings(_env_file=None)
    assert settings.recommendation_weights == settings.similarity_weights == weights
