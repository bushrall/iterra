"""Sizes and colors, drafts, recommendations, appeals and the audit log.

Only adds: no existing row is deleted, and nothing existing changes its
meaning.

- `listing_variants`: the sizes and colors of a listing, each with its own
  units. Existing listings have none and go on with their single quantity.
- `listings.section` is copied from the first line of the details of each
  listing ("Section" or "Type"), where the app has always stored it.
- `listing_drafts`; `listing_interests`, `searches`, `recommendation_*` and
  `users.interests` for the recommendations.
- `appeals`, and the reason and the previous and new status of each moderation
  decision. On PostgreSQL a trigger refuses any change to past decisions.

On PostgreSQL the whole migration runs in one transaction: it applies
completely or not at all.

Revision ID: 0005_discovery_and_moderation
Revises: 0004_stock
Create Date: 2026-12-24
"""

import json
from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0005_discovery_and_moderation"
down_revision: str | None = "0004_stock"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

NEW_TABLES = (
    "listing_variants",
    "listing_drafts",
    "listing_interests",
    "searches",
    "recommendation_feedback",
    "recommendation_profiles",
    "recommendation_links",
    "appeals",
)
SECTION_LABELS = ("Section", "Type")


def upgrade() -> None:
    bind = op.get_bind()
    sqlite = bind.dialect.name == "sqlite"
    inspector = sa.inspect(bind)
    # A local SQLite file may already have the new tables (create_all): keep them.
    existing = set(inspector.get_table_names())

    if "listing_variants" not in existing:
        op.create_table(
            "listing_variants",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("listing_id", sa.Integer(), nullable=False),
            sa.Column("position", sa.Integer(), nullable=False),
            sa.Column("size_key", sa.String(length=120), nullable=False),
            sa.Column("color_key", sa.String(length=120), nullable=False),
            sa.Column("size", sa.JSON(none_as_null=True), nullable=True),
            sa.Column("color", sa.JSON(none_as_null=True), nullable=True),
            sa.Column("initial_quantity", sa.Integer(), nullable=False),
            sa.Column("quantity", sa.Integer(), nullable=False),
            sa.CheckConstraint("size_key <> '' OR color_key <> ''", name="ck_listing_variants_not_empty"),
            sa.CheckConstraint("initial_quantity >= 0", name="ck_listing_variants_initial_quantity"),
            sa.CheckConstraint("quantity >= 0", name="ck_listing_variants_quantity"),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"]),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("listing_id", "size_key", "color_key", name="uq_listing_variants_choice"),
        )

    if "listing_drafts" not in existing:
        op.create_table(
            "listing_drafts",
            sa.Column("owner_id", sa.Integer(), nullable=False),
            sa.Column("id", sa.String(length=64), nullable=False),
            sa.Column("content", sa.JSON(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("edited_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["owner_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("owner_id", "id"),
        )
        op.create_index("ix_listing_drafts_edited_at", "listing_drafts", ["edited_at"])

    if "listing_interests" not in existing:
        op.create_table(
            "listing_interests",
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("listing_id", sa.Integer(), nullable=False),
            sa.Column("impressions", sa.Integer(), nullable=False),
            sa.Column("views", sa.Integer(), nullable=False),
            sa.Column("seconds", sa.Integer(), nullable=False),
            sa.Column("last_shown_at", sa.DateTime(timezone=True), nullable=True),
            sa.Column("last_viewed_at", sa.DateTime(timezone=True), nullable=True),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"], ondelete="CASCADE"),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("user_id", "listing_id"),
        )
        op.create_index("ix_listing_interests_listing_id", "listing_interests", ["listing_id"])

    if "searches" not in existing:
        op.create_table(
            "searches",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("text", sa.String(length=100), nullable=False),
            sa.Column("category_id", sa.String(length=32), nullable=True),
            sa.Column("section", sa.String(length=120), nullable=True),
            sa.Column("wilaya_ids", sa.JSON(), nullable=False),
            sa.Column("min_price", sa.Integer(), nullable=True),
            sa.Column("max_price", sa.Integer(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("id"),
        )
        op.create_index("ix_searches_user_id_id", "searches", ["user_id", "id"])

    if "recommendation_feedback" not in existing:
        op.create_table(
            "recommendation_feedback",
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("listing_id", sa.Integer(), nullable=False),
            sa.Column("kind", sa.String(length=16), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"], ondelete="CASCADE"),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("user_id", "listing_id"),
        )

    if "recommendation_profiles" not in existing:
        op.create_table(
            "recommendation_profiles",
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("preferences", sa.JSON(), nullable=False),
            sa.Column("feed", sa.JSON(), nullable=False),
            sa.Column("feed_id", sa.String(length=16), nullable=False),
            sa.Column("stale", sa.Boolean(), nullable=False),
            sa.Column("computed_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("user_id"),
        )

    if "recommendation_links" not in existing:
        op.create_table(
            "recommendation_links",
            sa.Column("kind", sa.String(length=8), nullable=False),
            sa.Column("source", sa.String(length=160), nullable=False),
            sa.Column("target", sa.String(length=160), nullable=False),
            sa.Column("score", sa.Float(), nullable=False),
            sa.Column("people", sa.Integer(), nullable=False),
            sa.PrimaryKeyConstraint("kind", "source", "target"),
        )

    if "appeals" not in existing:
        op.create_table(
            "appeals",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("action_id", sa.Integer(), nullable=False),
            sa.Column("user_id", sa.Integer(), nullable=False),
            sa.Column("message", sa.String(length=1000), nullable=False),
            sa.Column("status", sa.String(length=16), nullable=False),
            sa.Column("answer", sa.String(length=1000), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("decided_at", sa.DateTime(timezone=True), nullable=True),
            sa.ForeignKeyConstraint(["action_id"], ["moderation_actions.id"]),
            sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("action_id"),
        )
        op.create_index("ix_appeals_status", "appeals", ["status"])
        op.create_index("ix_appeals_user_id", "appeals", ["user_id"])

    def add(table: str, column: sa.Column) -> bool:
        if column.name in {c["name"] for c in inspector.get_columns(table)}:
            return False
        op.add_column(table, column)
        return True

    if add("listings", sa.Column("section", sa.String(length=120), nullable=True)):
        op.create_index("ix_listings_section", "listings", ["section"])
        _copy_sections(bind)
    add("users", sa.Column("interests", sa.JSON(none_as_null=True), nullable=True))
    add("moderation_actions", sa.Column("appeal_id", sa.Integer(), nullable=True))
    add("moderation_actions", sa.Column("reason", sa.String(length=32), server_default="", nullable=False))
    add("moderation_actions", sa.Column("previous_status", sa.String(length=24), server_default="", nullable=False))
    add("moderation_actions", sa.Column("new_status", sa.String(length=24), server_default="", nullable=False))

    for table in ("reservations", "stock_movements"):
        if "variant_id" in {c["name"] for c in inspector.get_columns(table)}:
            continue
        name = f"fk_{table}_variant_id"
        if sqlite:  # not batch mode, which replaces the table (see 0002)
            op.execute(
                f"ALTER TABLE {table} ADD COLUMN variant_id INTEGER CONSTRAINT {name} REFERENCES listing_variants (id)"
            )
        else:
            op.add_column(table, sa.Column("variant_id", sa.Integer(), nullable=True))
            op.create_foreign_key(name, table, "listing_variants", ["variant_id"], ["id"])

    if not sqlite:
        for table in NEW_TABLES:
            # Same protection as in 0001: Supabase's public REST API sees nothing.
            op.execute(f'ALTER TABLE "{table}" ENABLE ROW LEVEL SECURITY')
        op.execute(
            """
            CREATE FUNCTION iterra_keep_moderation_history() RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
            BEGIN
                RAISE EXCEPTION 'The moderation history cannot be changed';
            END $$
            """
        )
        op.execute(
            "CREATE TRIGGER moderation_actions_append_only BEFORE UPDATE OR DELETE ON moderation_actions"
            " FOR EACH ROW EXECUTE FUNCTION iterra_keep_moderation_history()"
        )


def _copy_sections(bind: sa.Connection) -> None:
    for listing_id, attributes in bind.execute(sa.text("SELECT id, attributes FROM listings")).all():
        lines = json.loads(attributes) if isinstance(attributes, str) else attributes
        first = lines[0] if isinstance(lines, list) and lines else {}
        if first.get("label", {}).get("en") in SECTION_LABELS and first.get("value", {}).get("en"):
            bind.execute(
                sa.text("UPDATE listings SET section = :section WHERE id = :id"),
                {"section": first["value"]["en"][:120], "id": listing_id},
            )


def downgrade() -> None:
    # Deliberately not implemented: it would delete sizes, drafts, appeals and
    # part of the audit log.
    raise NotImplementedError("Refusing to drop sizes, drafts and appeals. Restore a backup instead.")
