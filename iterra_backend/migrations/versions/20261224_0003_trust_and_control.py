"""Reservation approval, message editing and deletion, personal inbox state,
email codes, Google sign-in, moderation.

Additive only: new nullable columns, new columns with a default, new tables
and new indexes. No existing row is changed, dropped or rewritten:

- existing accounts keep working and are not forced to verify their email
  (`must_verify_email` is false for them);
- existing reservations stay confirmed (`status = 'active'`).

On PostgreSQL the whole migration runs in one transaction: it applies
completely or not at all. The previous server version ignores what is new.

Revision ID: 0003_trust_and_control
Revises: 0002_accounts_and_deals
Create Date: 2026-12-24
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0003_trust_and_control"
down_revision: str | None = "0002_accounts_and_deals"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

NEW_TABLES = ("conversation_states", "hidden_messages", "email_codes", "moderation_actions")
_PENDING = sa.text("status = 'pending'")


def _time(name: str) -> sa.Column:
    return sa.Column(name, sa.DateTime(timezone=True), nullable=True)


def upgrade() -> None:
    sqlite = op.get_bind().dialect.name == "sqlite"
    inspector = sa.inspect(op.get_bind())
    # A local SQLite file may already have everything (create_all): keep it.
    existing = set(inspector.get_table_names())

    def add_columns(table: str, *columns: sa.Column) -> None:
        present = {c["name"] for c in inspector.get_columns(table)}
        for column in columns:
            if column.name not in present:
                op.add_column(table, column)

    def add_index(name: str, table: str, columns: list[str], **options) -> None:
        if table not in existing or name not in {i["name"] for i in inspector.get_indexes(table)}:
            op.create_index(name, table, columns, **options)

    # ---- Accounts ----
    add_columns(
        "users",
        _time("email_verified_at"),
        sa.Column("must_verify_email", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("google_sub", sa.String(length=64), nullable=True),
        _time("restricted_until"),
        _time("suspended_at"),
        _time("suspended_until"),
    )
    add_index("ix_users_google_sub", "users", ["google_sub"], unique=True)
    add_index("ix_users_suspended_at", "users", ["suspended_at"])

    # ---- Chat ----
    add_columns("conversations", sa.Column("revision", sa.Integer(), nullable=False, server_default="0"))
    add_columns(
        "messages",
        _time("edited_at"),
        _time("deleted_at"),
        sa.Column("revision", sa.Integer(), nullable=False, server_default="0"),
    )

    # ---- Reservations ----
    add_columns("reservations", _time("answered_at"))
    add_index(
        "uq_reservations_one_pending", "reservations", ["conversation_id"],
        unique=True, sqlite_where=_PENDING, postgresql_where=_PENDING,
    )
    add_index("ix_reservations_listing_id", "reservations", ["listing_id"])

    # ---- Reports ----
    add_columns("reports", sa.Column("evidence", sa.JSON(), nullable=True), _time("updated_at"))
    if "conversation_id" not in {c["name"] for c in inspector.get_columns("reports")}:
        if sqlite:  # not batch mode, which replaces the table (see 0002)
            op.execute(
                "ALTER TABLE reports ADD COLUMN conversation_id INTEGER "
                "CONSTRAINT fk_reports_conversation_id REFERENCES conversations (id)"
            )
        else:
            op.add_column("reports", sa.Column("conversation_id", sa.Integer(), nullable=True))
            op.create_foreign_key(
                "fk_reports_conversation_id", "reports", "conversations", ["conversation_id"], ["id"]
            )
    add_index("ix_reports_status", "reports", ["status"])

    # ---- New tables ----
    if "conversation_states" not in existing:
        op.create_table(
            "conversation_states",
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("conversation_id", sa.Integer(), nullable=False),
            _time("pinned_at"),
            _time("flagged_at"),
            sa.Column("cleared_id", sa.Integer(), nullable=False, server_default="0"),
            sa.ForeignKeyConstraint(["conversation_id"], ["conversations.id"], ondelete="CASCADE"),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("user_id", "conversation_id"),
        )
        op.create_index("ix_conversation_states_conversation_id", "conversation_states", ["conversation_id"])

    if "hidden_messages" not in existing:
        op.create_table(
            "hidden_messages",
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("message_id", sa.Integer(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["message_id"], ["messages.id"], ondelete="CASCADE"),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("user_id", "message_id"),
        )
        op.create_index("ix_hidden_messages_message_id", "hidden_messages", ["message_id"])

    if "email_codes" not in existing:
        op.create_table(
            "email_codes",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("purpose", sa.String(length=16), nullable=False),
            sa.Column("code_hash", sa.String(length=64), nullable=False),
            sa.Column("code_salt", sa.String(length=32), nullable=False),
            sa.Column("attempts_left", sa.Integer(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
            _time("closed_at"),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("id"),
        )
        op.create_index("ix_email_codes_user_id_purpose", "email_codes", ["user_id", "purpose"])

    if "moderation_actions" not in existing:
        op.create_table(
            "moderation_actions",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("moderator_id", sa.Integer(), nullable=False),
            sa.Column("report_id", sa.Integer(), nullable=True),
            sa.Column("user_id", sa.Integer(), nullable=True),
            sa.Column("listing_id", sa.Integer(), nullable=True),
            sa.Column("action", sa.String(length=24), nullable=False),
            sa.Column("note", sa.String(length=1000), nullable=False),
            _time("until"),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"]),
            sa.ForeignKeyConstraint(["moderator_id"], ["users.id"]),
            sa.ForeignKeyConstraint(["report_id"], ["reports.id"]),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
            sa.PrimaryKeyConstraint("id"),
        )
        op.create_index("ix_moderation_actions_report_id", "moderation_actions", ["report_id"])
        op.create_index("ix_moderation_actions_user_id", "moderation_actions", ["user_id"])

    if not sqlite:
        # Same protection as in 0001: Supabase's public REST API sees nothing.
        for table in NEW_TABLES:
            op.execute(f'ALTER TABLE "{table}" ENABLE ROW LEVEL SECURITY')


def downgrade() -> None:
    # Deliberately not implemented: it would lose decisions, deletions and
    # verifications. The previous server version runs on this schema.
    raise NotImplementedError("Refusing to drop columns and tables. Restore a backup instead.")
