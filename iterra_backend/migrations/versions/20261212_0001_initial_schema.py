"""Initial schema: the existing listings and publish_keys tables.

Written by hand from app/models/listing.py and app/models/publish_key.py
(the schema create_all() produced in Sprint 1); no table or column was added.
tests/test_migrations.py checks that this migration and the models match.

Safe on a database that create_all() already filled (the local SQLite file
of Sprint 1): a table that already exists is left as it is, with its data,
and the database is only marked as being at this revision.

Revision ID: 0001_initial_schema
Revises:
Create Date: 2026-12-12
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0001_initial_schema"
down_revision: str | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def _existing_tables() -> set[str]:
    return set(sa.inspect(op.get_bind()).get_table_names())


def upgrade() -> None:
    existing = _existing_tables()

    if "listings" not in existing:
        op.create_table(
            "listings",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("title", sa.String(length=80), nullable=False),
            sa.Column("description", sa.Text(), nullable=False),
            sa.Column("price", sa.Integer(), nullable=False),
            sa.Column("category_id", sa.String(length=32), nullable=False),
            sa.Column("condition", sa.String(length=24), nullable=False),
            sa.Column("wilaya_id", sa.String(length=32), nullable=False),
            sa.Column("seller_id", sa.String(length=64), nullable=False),
            sa.Column("open_to_offers", sa.Boolean(), nullable=False),
            sa.Column("status", sa.String(length=16), nullable=False),
            sa.Column("photo_count", sa.Integer(), nullable=False),
            sa.Column("image_refs", sa.JSON(), nullable=False),
            sa.Column("attributes", sa.JSON(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.CheckConstraint("price > 0", name="ck_listings_price_positive"),
            sa.CheckConstraint("photo_count >= 1", name="ck_listings_photo_count"),
            sa.PrimaryKeyConstraint("id"),
        )
        op.create_index("ix_listings_category_id", "listings", ["category_id"])
        op.create_index("ix_listings_wilaya_id", "listings", ["wilaya_id"])
        op.create_index("ix_listings_seller_id", "listings", ["seller_id"])
        op.create_index("ix_listings_created_at", "listings", ["created_at"])

    if "publish_keys" not in existing:
        op.create_table(
            "publish_keys",
            sa.Column("key", sa.String(length=64), nullable=False),
            sa.Column("listing_id", sa.Integer(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"], ondelete="CASCADE"),
            sa.PrimaryKeyConstraint("key"),
        )
        op.create_index("ix_publish_keys_listing_id", "publish_keys", ["listing_id"])

    if op.get_bind().dialect.name == "postgresql":
        # Supabase also publishes every table of the `public` schema through
        # its automatic REST API (anon / authenticated roles). Row Level
        # Security with no policy closes that door: those roles see and
        # change nothing. The backend connects as the tables' owner, which
        # RLS does not restrict, so the API keeps working. Re-running this
        # is harmless.
        for table in ("listings", "publish_keys", "alembic_version"):
            op.execute(f'ALTER TABLE "{table}" ENABLE ROW LEVEL SECURITY')


def downgrade() -> None:
    # Deliberately not implemented: going below the first revision would
    # mean dropping the tables and every listing in them.
    raise NotImplementedError("Refusing to drop the listings and publish_keys tables. Restore a backup instead.")
