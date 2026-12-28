"""Alembic migrations: the initial migration builds exactly the schema of the
models, keeps data that create_all() stored before, and the API works on a
migrated database.

The PostgreSQL tests run only when ITERRA_TEST_POSTGRES_URL names a
throw-away test server (never Supabase), e.g.
    ITERRA_TEST_POSTGRES_URL=postgresql://postgres@127.0.0.1:5432/postgres
Each run works in its own new schema, dropped at the end.
"""

import json
import os
import uuid
from collections.abc import Iterator
from pathlib import Path

import pytest
from alembic import command
from alembic.autogenerate import compare_metadata
from alembic.config import Config
from alembic.migration import MigrationContext
from alembic.script import ScriptDirectory
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, inspect, text
from sqlalchemy.orm import sessionmaker

from app.core.config import BACKEND_DIR, Settings, get_settings
from app.database import Base, create_db_engine, get_db, init_db, normalize_database_url
from app.main import create_app
from app.core.security import hash_password
from tests.conftest import PASSWORD, sign_in
from tests.shared import same, things

HEAD = "0005_discovery_and_moderation"
SPRINT_1 = "0001_initial_schema"
TABLES = set(Base.metadata.tables) | {"alembic_version"}


def alembic_config(url: str) -> Config:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.attributes["database_url"] = url
    cfg.attributes["configure_logger"] = False
    return cfg


def upgrade(url: str, revision: str = "head") -> None:
    command.upgrade(alembic_config(url), revision)


def current_revision(engine) -> str | None:
    with engine.connect() as conn:
        return MigrationContext.configure(conn).get_current_revision()


def schema_differences(engine) -> list:
    with engine.connect() as conn:
        return compare_metadata(MigrationContext.configure(conn, opts={"compare_type": True}), Base.metadata)


def client_on(engine) -> TestClient:
    session_factory = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)

    def override_get_db():
        db = session_factory()
        try:
            yield db
        finally:
            db.close()

    app = create_app()
    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_settings] = lambda: Settings(_env_file=None)
    return TestClient(app)


def exercise_api(client: TestClient, valid_listing: dict) -> None:
    """Publication, idempotent retry, Arabic text and pagination."""
    sign_in(client)
    headers = {"Idempotency-Key": "draft_abcdefgh"}
    first = client.post("/listings", json=valid_listing, headers=headers)
    assert first.status_code == 201, first.text
    again = client.post("/listings", json=valid_listing, headers=headers)
    assert again.status_code == 201
    assert again.headers["Idempotent-Replayed"] == "true"
    assert again.json()["id"] == first.json()["id"]
    second = client.post("/listings", json={**valid_listing, "title": "Second"})
    assert second.status_code == 201
    page = client.get("/listings", params={"limit": 1}).json()
    assert page["total"] == 2 and page["count"] == 1
    assert page["items"][0]["title"] == "Second"  # newest first
    rest = client.get("/listings", params={"limit": 1, "offset": 1}).json()["items"][0]
    assert rest["attributes"][0]["label"]["ar"] == "المقاس"
    assert rest["created_at"].endswith("Z")
    bad = client.post("/listings", json={**valid_listing, "price": 0})
    assert bad.status_code == 422
    assert client.get("/listings").json()["total"] == 2
    assert client.get("/health").json() == {"status": "ok"}


# ---- Structure ------------------------------------------------------------


def test_single_head_revision():
    scripts = ScriptDirectory.from_config(alembic_config("sqlite:///:memory:"))
    assert scripts.get_heads() == [HEAD]


def test_alembic_ini_holds_no_database_url():
    ini = (BACKEND_DIR / "alembic.ini").read_text(encoding="utf-8")
    assert "sqlalchemy.url" not in ini


# ---- SQLite -----------------------------------------------------------------


@pytest.fixture
def sqlite_url(tmp_path: Path) -> str:
    return f"sqlite:///{tmp_path / 'migrated.db'}"


def test_upgrade_creates_the_model_schema_on_sqlite(sqlite_url):
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        assert set(inspect(engine).get_table_names()) == TABLES
        assert current_revision(engine) == HEAD
        assert schema_differences(engine) == []
    finally:
        engine.dispose()


def assert_constraints(engine) -> None:
    """What compare_metadata does not check: CHECK constraints and the
    foreign key's ON DELETE rule."""
    insp = inspect(engine)
    checks = {c["name"]: c["sqltext"] for c in insp.get_check_constraints("listings")}
    assert set(checks) == {
        "ck_listings_price_positive", "ck_listings_photo_count", "ck_listings_initial_quantity", "ck_listings_quantity"
    }
    assert "price > 0" in checks["ck_listings_price_positive"]
    assert "photo_count >= 1" in checks["ck_listings_photo_count"]
    (fk,) = insp.get_foreign_keys("publish_keys")
    assert fk["referred_table"] == "listings"
    assert fk["constrained_columns"] == ["listing_id"] and fk["referred_columns"] == ["id"]
    assert (fk.get("options") or {}).get("ondelete", "").upper() == "CASCADE"
    assert insp.get_pk_constraint("listings")["constrained_columns"] == ["id"]
    assert insp.get_pk_constraint("publish_keys")["constrained_columns"] == ["key"]


def clauses(sql: str) -> str:
    """The columns and constraints of a CREATE TABLE, sorted: their order has
    no meaning, and Alembic and create_all() list foreign keys differently."""
    head, _, body = " ".join(sql.split()).partition("(")
    parts, depth, current = [], 0, ""
    for char in body.rpartition(")")[0]:
        depth += (char == "(") - (char == ")")
        if char == "," and depth == 0:
            parts.append(current.strip())
            current = ""
        else:
            current += char
    return f"{head}({', '.join(sorted([*parts, current.strip()]))})"


def sqlite_ddl(path: Path) -> set[tuple[str, str, str]]:
    import sqlite3

    con = sqlite3.connect(path)
    try:
        rows = con.execute(
            "SELECT type, name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' AND name != 'alembic_version'"
        ).fetchall()
    finally:
        con.close()
    return {(t, n, clauses(sql) if t == "table" else " ".join((sql or "").split())) for t, n, sql in rows}


# Tables that got columns by ALTER TABLE, which writes them in another place of
# the statement than create_all(). schema_differences() compares those.
ALTERED = {"listings", "users", "conversations", "messages", "reservations", "reports", "stock_movements", "moderation_actions"}


def without_altered_tables(ddl: set) -> set:
    return {row for row in ddl if row[0] != "table" or row[1] not in ALTERED}


def test_migration_ddl_equals_create_all_ddl_on_sqlite(tmp_path):
    """The migrations build the very same tables, columns, types, defaults,
    constraints and indexes as create_all() on the models."""
    migrated, created = tmp_path / "migrated.db", tmp_path / "created.db"
    upgrade(f"sqlite:///{migrated}")
    engine = create_db_engine(f"sqlite:///{created}")
    try:
        init_db(engine)
    finally:
        engine.dispose()
    assert without_altered_tables(sqlite_ddl(migrated)) == without_altered_tables(sqlite_ddl(created))
    indexes = sum(len(t.indexes) for t in Base.metadata.tables.values())
    assert len(sqlite_ddl(migrated)) == len(sqlite_ddl(created)) == len(Base.metadata.tables) + indexes


def sprint_1_database(url: str) -> None:
    """A database as Sprint 1 left it: one listing and its publish key."""
    upgrade(url, SPRINT_1)
    engine = create_db_engine(url, settings=Settings(_env_file=None))
    try:
        with engine.begin() as conn:
            conn.execute(
                text(
                    "INSERT INTO listings (id, title, description, price, category_id, condition, wilaya_id, seller_id,"
                    " open_to_offers, status, photo_count, image_refs, attributes, created_at)"
                    " VALUES (1, 'Old lamp', '', 900, 'home', 'good', 'oran', 'me', true, 'active', 1, '[]', '[]',"
                    " '2026-12-10 10:00:00')"
                )
            )
            conn.execute(
                text("INSERT INTO publish_keys (key, listing_id, created_at) VALUES ('draft_old00001', 1, '2026-12-10 10:00:00')")
            )
    finally:
        engine.dispose()


def assert_sprint_1_data_kept(engine) -> None:
    with engine.connect() as conn:
        row = conn.execute(text("SELECT title, price, seller_id, owner_id, status FROM listings")).one()
        assert tuple(row) == ("Old lamp", 900, "me", None, "active")
        assert conn.execute(text("SELECT key, listing_id FROM publish_keys")).one() == ("draft_old00001", 1)
    (fk,) = inspect(engine).get_foreign_keys("listings")
    assert (fk["referred_table"], fk["constrained_columns"]) == ("users", ["owner_id"])
    # Nobody owns it, so nobody could answer: it is kept but not offered.
    with client_on(engine) as c:
        assert c.get("/listings").json()["total"] == 0
        assert c.get("/listings/1").status_code == 404


def test_upgrade_keeps_the_sprint_1_data_on_sqlite(sqlite_url):
    sprint_1_database(sqlite_url)
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        assert schema_differences(engine) == []
        assert_sprint_1_data_kept(engine)
    finally:
        engine.dispose()


def test_starting_on_a_sprint_1_sqlite_file_adds_what_is_missing(sqlite_url):
    """Local development without Alembic: init_db() at start-up is enough."""
    sprint_1_database(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        init_db(engine)
        assert schema_differences(engine) == []
        assert_sprint_1_data_kept(engine)
    finally:
        engine.dispose()


def deployed_database(url: str) -> None:
    """A database as version 0002 left it: two people, a running reservation,
    a chat and a report."""
    upgrade(url, "0002_accounts_and_deals")
    engine = create_db_engine(url, settings=Settings(_env_file=None))
    day = "'2026-12-21 10:00:00'"
    person = (
        "INSERT INTO users (id, email, username, display_name, password_hash, wilaya_id, bio, language, contact_policy,"
        " muted_channels, quiet_hours, failed_logins, created_at)"
        " VALUES ({0}, '{1}@example.test', '{1}', '{1}', :hash, 'alger', '', 'fr', 'anyone', '[]', false, 0, " + day + ")"
    )
    try:
        with engine.begin() as conn:
            for number, name in ((1, "amel"), (2, "bilal")):
                conn.execute(text(person.format(number, name)), {"hash": hash_password(PASSWORD)})
            for statement in (
                "INSERT INTO listings (id, title, description, price, category_id, condition, wilaya_id, seller_id, owner_id,"
                " open_to_offers, status, photo_count, image_refs, attributes, created_at)"
                f" VALUES (1, 'Lamp', '', 900, 'home', 'good', 'oran', '1', 1, true, 'reserved', 1, '[]', '[]', {day})",
                "INSERT INTO conversations (id, listing_id, buyer_id, seller_id, buyer_read_id, seller_read_id, created_at,"
                f" updated_at) VALUES (1, 1, 2, 1, 0, 0, {day}, {day})",
                "INSERT INTO reservations (id, conversation_id, listing_id, buyer_id, price, status, created_at, expires_at)"
                f" VALUES (1, 1, 1, 2, 900, 'active', {day}, '2099-01-01 00:00:00')",
                "INSERT INTO messages (id, conversation_id, sender_id, kind, body, reservation_id, created_at) VALUES"
                f" (1, 1, 2, 'text', 'Bonjour', NULL, {day}), (2, 1, 2, 'reservation', '', 1, {day})",
                "INSERT INTO reports (id, reporter_id, target, user_id, reason, details, status, created_at)"
                f" VALUES (1, 2, 'person', 1, 'scam', '', 'received', {day})",
                # Sold through the app, and marked as sold by hand.
                "INSERT INTO listings (id, title, description, price, category_id, condition, wilaya_id, seller_id, owner_id,"
                " open_to_offers, status, photo_count, image_refs, attributes, created_at)"
                f" VALUES (2, 'Chair', '', 700, 'home', 'good', 'oran', '1', 1, true, 'sold', 1, '[]', '[]', {day}),"
                f" (3, 'Table', '', 700, 'home', 'good', 'oran', '1', 1, true, 'sold', 1, '[]', '[]', {day}),"
                f" (4, 'Shelf', '', 700, 'home', 'good', 'oran', '1', 1, true, 'active', 1, '[]', '[]', {day})",
                "INSERT INTO conversations (id, listing_id, buyer_id, seller_id, buyer_read_id, seller_read_id, created_at,"
                f" updated_at) VALUES (2, 2, 2, 1, 0, 0, {day}, {day})",
                "INSERT INTO reservations (id, conversation_id, listing_id, buyer_id, price, status, created_at, expires_at,"
                f" closed_at) VALUES (2, 2, 2, 2, 700, 'completed', {day}, {day}, {day})",
            ):
                conn.execute(text(statement))
            if engine.dialect.name == "postgresql":  # ids were given above: move the counters past them
                for table in ("users", "listings", "conversations", "reservations", "messages", "reports"):
                    conn.execute(text(f"SELECT setval(pg_get_serial_sequence('{table}', 'id'), 10)"))
    finally:
        engine.dispose()


def assert_deployed_data_works(engine) -> None:
    """Everybody signs in as before and carries on where they were."""
    with client_on(engine) as c:
        tokens = []
        for name in ("amel", "bilal"):
            answer = c.post("/auth/login", json={"email": f"{name}@example.test", "password": PASSWORD})
            assert answer.status_code == 200, answer.text
            assert not answer.json()["user"]["must_verify_email"]
            tokens.append({"Authorization": f"Bearer {answer.json()['token']}"})
        amel, bilal = tokens
        snapshot = c.get("/conversations/1", headers=bilal).json()
        assert [m["body"] for m in snapshot["messages"]] == ["Bonjour", ""]
        assert snapshot["conversation"]["reservations"][0]["status"] == "active"
        assert c.get("/me/reservation-requests", headers=amel).json()[0]["status"] == "active"
        stock = {
            i["title"]: (i["status"], i["initial_quantity"], i["available_quantity"], i["reserved_quantity"], i["sold_quantity"])
            for i in c.get("/me/listings", headers=amel).json()
        }
        assert stock == {
            "Lamp": ("reserved", 1, 0, 1, 0),
            "Chair": ("sold", 1, 0, 0, 1),
            "Table": ("sold", 1, 0, 0, 0),
            "Shelf": ("active", 1, 1, 0, 0),
        }
        assert c.get("/me/reports", headers=bilal).json()[0]["status"] == "submitted"
        code = c.post("/reservations/1/handover-code", headers=amel).json()["code"]
        assert c.post("/reservations/1/handover-confirm", json={"code": code}, headers=bilal).status_code == 200
        lamp = c.get("/listings/1", headers=bilal).json()
        assert (lamp["status"], lamp["available_quantity"], lamp["sold_quantity"]) == ("sold", 0, 1)


def test_the_deployed_data_carries_on_after_the_upgrade(sqlite_url):
    deployed_database(sqlite_url)
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        assert schema_differences(engine) == []
        assert_deployed_data_works(engine)
    finally:
        engine.dispose()


def check_sections_and_history(url: str) -> None:
    """What 0005 copies and what it leaves alone."""
    upgrade(url, "0004_stock")
    engine = create_db_engine(url, settings=Settings(_env_file=None))
    try:
        details = {
            1: [things("Laptops", brand="Lenovo")],
            2: [[{"label": same("Type"), "value": same("Sofa")}]],
            3: [[{"label": same("Size"), "value": same("M")}]],
            4: [[]],
        }
        with engine.begin() as conn:
            conn.execute(
                text(
                    "INSERT INTO users (id, email, username, display_name, password_hash, wilaya_id, bio, language, contact_policy,"
                    " muted_channels, quiet_hours, failed_logins, created_at)"
                    " VALUES (1, 'a@example.test', 'amel', 'Amel', 'x', 'alger', '', 'en', 'anyone', '[]', false, 0, '2026-12-10 10:00:00')"
                )
            )
            for listing_id, (lines,) in details.items():
                conn.execute(
                    text(
                        "INSERT INTO listings (id, title, description, price, category_id, condition, wilaya_id, seller_id,"
                        " open_to_offers, status, photo_count, image_refs, attributes, created_at)"
                        " VALUES (:id, 'x', '', 900, 'tech', 'good', 'oran', 'me', true, 'active', 1, '[]', :lines,"
                        " '2026-12-10 10:00:00')"
                    ),
                    {"id": listing_id, "lines": json.dumps(lines, ensure_ascii=False)},
                )
            conn.execute(
                text(
                    "INSERT INTO moderation_actions (moderator_id, action, note, created_at)"
                    " VALUES (1, 'review', 'kept', '2026-12-10 10:00:00')"
                )
            )
        upgrade(url)
        assert schema_differences(engine) == []
        with engine.connect() as conn:
            assert dict(conn.execute(text("SELECT id, section FROM listings")).all()) == {
                1: "Laptops", 2: "Sofa", 3: None, 4: None,
            }  # fmt: skip
            assert conn.execute(text("SELECT note, reason, new_status FROM moderation_actions")).one() == ("kept", "", "")
    finally:
        engine.dispose()


def test_existing_listings_get_their_section(sqlite_url):
    check_sections_and_history(sqlite_url)


def test_starting_on_an_older_local_file_adds_what_is_missing(sqlite_url):
    deployed_database(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        init_db(engine)
        init_db(engine)
        assert schema_differences(engine) == []
        assert_deployed_data_works(engine)
    finally:
        engine.dispose()


def test_constraints_match_the_models_on_sqlite(sqlite_url):
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        assert_constraints(engine)
    finally:
        engine.dispose()


def test_upgrade_twice_is_harmless(sqlite_url):
    upgrade(sqlite_url)
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        assert current_revision(engine) == HEAD
    finally:
        engine.dispose()


def test_upgrade_keeps_a_database_created_by_create_all(sqlite_url, valid_listing):
    """The Sprint 1 SQLite file has the tables but no alembic_version."""
    engine = create_db_engine(sqlite_url)
    try:
        init_db(engine)
        with client_on(engine) as c:
            sign_in(c)
            assert c.post("/listings", json=valid_listing, headers={"Idempotency-Key": "draft_keep0001"}).status_code == 201
        upgrade(sqlite_url)
        assert current_revision(engine) == HEAD
        assert schema_differences(engine) == []
        with client_on(engine) as c:
            sign_in(c)
            items = c.get("/listings").json()
            assert items["total"] == 1
            replay = c.post("/listings", json=valid_listing, headers={"Idempotency-Key": "draft_keep0001"})
            assert replay.headers["Idempotent-Replayed"] == "true"
    finally:
        engine.dispose()


def test_downgrade_refuses_to_drop_tables(sqlite_url):
    upgrade(sqlite_url)
    for target in (SPRINT_1, "base"):
        with pytest.raises(NotImplementedError):
            command.downgrade(alembic_config(sqlite_url), target)
    engine = create_db_engine(sqlite_url)
    try:
        assert {"listings", "publish_keys"} <= set(inspect(engine).get_table_names())
    finally:
        engine.dispose()


def test_api_works_on_a_migrated_sqlite_database(sqlite_url, valid_listing):
    upgrade(sqlite_url)
    engine = create_db_engine(sqlite_url)
    try:
        with client_on(engine) as c:
            exercise_api(c, valid_listing)
    finally:
        engine.dispose()


# ---- PostgreSQL (optional local test server) ---------------------------------

POSTGRES_URL = os.environ.get("ITERRA_TEST_POSTGRES_URL", "").strip()
needs_postgres = pytest.mark.skipif(
    not POSTGRES_URL, reason="set ITERRA_TEST_POSTGRES_URL to a throw-away PostgreSQL server to run"
)


@pytest.fixture
def postgres_url() -> Iterator[str]:
    """A URL whose connections work in a brand-new schema, dropped afterwards."""
    pytest.importorskip("psycopg")
    schema = f"iterra_test_{uuid.uuid4().hex[:12]}"
    admin = create_engine(normalize_database_url(POSTGRES_URL))
    with admin.begin() as conn:
        conn.execute(text(f'CREATE SCHEMA "{schema}"'))
    url = normalize_database_url(POSTGRES_URL).update_query_dict({"options": f"-csearch_path={schema}"})
    try:
        yield url.render_as_string(hide_password=False)
    finally:
        with admin.begin() as conn:
            conn.execute(text(f'DROP SCHEMA "{schema}" CASCADE'))
        admin.dispose()


@needs_postgres
def test_upgrade_creates_the_model_schema_on_postgres(postgres_url):
    upgrade(postgres_url)
    engine = create_db_engine(postgres_url, settings=Settings(_env_file=None))
    try:
        assert set(inspect(engine).get_table_names()) == TABLES
        assert current_revision(engine) == HEAD
        assert schema_differences(engine) == []
        assert_constraints(engine)
        upgrade(postgres_url)  # running it again on deploy is harmless
        assert current_revision(engine) == HEAD
    finally:
        engine.dispose()


@needs_postgres
def test_upgrade_keeps_the_sprint_1_data_on_postgres(postgres_url):
    sprint_1_database(postgres_url)
    upgrade(postgres_url)
    engine = create_db_engine(postgres_url, settings=Settings(_env_file=None))
    try:
        assert schema_differences(engine) == []
        assert_sprint_1_data_kept(engine)
    finally:
        engine.dispose()


@needs_postgres
def test_the_deployed_data_carries_on_after_the_upgrade_on_postgres(postgres_url):
    deployed_database(postgres_url)
    upgrade(postgres_url)
    engine = create_db_engine(postgres_url, settings=Settings(_env_file=None))
    try:
        assert schema_differences(engine) == []
        with engine.connect() as conn:
            open_tables = conn.execute(
                text("SELECT relname FROM pg_class WHERE relkind = 'r' AND NOT relrowsecurity"
                     " AND relnamespace = current_schema()::regnamespace")
            ).scalars().all()
        assert set(open_tables) <= {"alembic_version"}
        assert_deployed_data_works(engine)
    finally:
        engine.dispose()


@needs_postgres
def test_api_works_on_a_migrated_postgres_database(postgres_url, valid_listing):
    upgrade(postgres_url)
    engine = create_db_engine(postgres_url, settings=Settings(_env_file=None))
    try:
        with client_on(engine) as c:
            exercise_api(c, valid_listing)
        with engine.connect() as conn:
            raw = conn.execute(text("SELECT attributes::text FROM listings ORDER BY id LIMIT 1")).scalar_one()
            assert "المقاس" in raw  # stored as UTF-8 text, not \u escapes
            # The check constraints exist in PostgreSQL too.
            names = {c["name"] for c in inspect(conn).get_check_constraints("listings")}
            assert {"ck_listings_price_positive", "ck_listings_photo_count"} <= names
            # Row Level Security is on (Supabase's public REST API sees
            # nothing), while the owner used by the backend still works.
            rls = dict(
                conn.execute(
                    text(
                        "SELECT relname, relrowsecurity FROM pg_class "
                        "WHERE relnamespace = current_schema()::regnamespace AND relkind = 'r'"
                    )
                ).all()
            )
            assert rls == {table: True for table in TABLES}
        # A role like Supabase's `anon`, even with SELECT granted, sees no row.
        role = f"iterra_anon_{uuid.uuid4().hex[:8]}"
        with engine.begin() as conn:
            conn.execute(text(f'CREATE ROLE "{role}" NOLOGIN'))
            try:
                conn.execute(text(f'GRANT USAGE ON SCHEMA "{conn.execute(text("SELECT current_schema()")).scalar_one()}" TO "{role}"'))
                conn.execute(text(f'GRANT SELECT ON listings TO "{role}"'))
                conn.execute(text(f'SET LOCAL ROLE "{role}"'))
                assert conn.execute(text("SELECT count(*) FROM listings")).scalar_one() == 0
                conn.execute(text("RESET ROLE"))
                assert conn.execute(text("SELECT count(*) FROM listings")).scalar_one() == 2
            finally:
                conn.execute(text("RESET ROLE"))
                conn.execute(text(f'REVOKE ALL ON listings FROM "{role}"'))
                conn.execute(text(f'REVOKE ALL ON SCHEMA "{conn.execute(text("SELECT current_schema()")).scalar_one()}" FROM "{role}"'))
                conn.execute(text(f'DROP ROLE "{role}"'))
    finally:
        engine.dispose()


@needs_postgres
def test_existing_listings_get_their_section_on_postgres(postgres_url):
    check_sections_and_history(postgres_url)


@needs_postgres
def test_the_public_api_of_supabase_sees_no_table(postgres_url):
    upgrade(postgres_url)
    engine = create_db_engine(postgres_url, settings=Settings(_env_file=None))
    try:
        with engine.connect() as conn:
            open_tables = set(
                conn.execute(
                    text(
                        "SELECT relname FROM pg_class WHERE relkind = 'r' AND NOT relrowsecurity"
                        " AND relnamespace = current_schema()::regnamespace"
                    )
                ).scalars()
            )
        assert open_tables <= {"alembic_version"}
    finally:
        engine.dispose()
