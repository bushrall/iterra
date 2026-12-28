"""Several units per listing: stock, units per reservation, stock history.

- Every existing listing gets a quantity of 1, every existing reservation 1
  unit. Statuses stay as they are: a sold item stays sold, a reserved one
  reserved, because the stock is counted from the same reservations.
- `uq_reservations_one_active` allowed one confirmed reservation per item. With
  several units it becomes one per conversation; the stock itself is protected
  by the lock on the listing.

On PostgreSQL the whole migration runs in one transaction: it applies
completely or not at all.

Revision ID: 0004_stock
Revises: 0003_trust_and_control
Create Date: 2026-12-24
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0004_stock"
down_revision: str | None = "0003_trust_and_control"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

_ACTIVE = sa.text("status = 'active'")
CHECKS = (
    ("listings", "initial_quantity", "ck_listings_initial_quantity", "initial_quantity >= 1"),
    ("listings", "quantity", "ck_listings_quantity", "quantity >= 0"),
    ("reservations", "quantity", "ck_reservations_quantity", "quantity >= 1"),
)


def upgrade() -> None:
    sqlite = op.get_bind().dialect.name == "sqlite"
    inspector = sa.inspect(op.get_bind())
    # A local SQLite file may already have everything (create_all): keep it.
    existing = set(inspector.get_table_names())

    for table, column, name, rule in CHECKS:
        if column in {c["name"] for c in inspector.get_columns(table)}:
            continue
        if sqlite:  # not batch mode, which replaces the table (see 0002)
            op.execute(
                f"ALTER TABLE {table} ADD COLUMN {column} INTEGER DEFAULT '1' NOT NULL CONSTRAINT {name} CHECK ({rule})"
            )
        else:
            op.add_column(table, sa.Column(column, sa.Integer(), nullable=False, server_default="1"))
            op.create_check_constraint(name, table, rule)

    # A sold listing without a completed reservation (changed by hand): nothing
    # is left of it either.
    op.execute(
        "UPDATE listings SET quantity = 0 WHERE status = 'sold' AND NOT EXISTS (SELECT 1 FROM reservations"
        " WHERE reservations.listing_id = listings.id AND reservations.status = 'completed')"
    )

    indexes = {i["name"] for i in inspector.get_indexes("reservations")}
    if "uq_reservations_active_per_conversation" not in indexes:
        op.create_index(
            "uq_reservations_active_per_conversation", "reservations", ["conversation_id"],
            unique=True, sqlite_where=_ACTIVE, postgresql_where=_ACTIVE,
        )
    if "uq_reservations_one_active" in indexes:
        op.drop_index("uq_reservations_one_active", table_name="reservations")

    if "stock_movements" not in existing:
        op.create_table(
            "stock_movements",
            sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
            sa.Column("listing_id", sa.Integer(), nullable=False),
            sa.Column("kind", sa.String(length=16), nullable=False),
            sa.Column("units", sa.Integer(), nullable=False),
            sa.Column("available", sa.Integer(), nullable=False),
            sa.Column("reservation_id", sa.Integer(), nullable=True),
            sa.Column("actor_id", sa.Integer(), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.ForeignKeyConstraint(["actor_id"], ["users.id"]),
            sa.ForeignKeyConstraint(["listing_id"], ["listings.id"]),
            sa.ForeignKeyConstraint(["reservation_id"], ["reservations.id"]),
            sa.PrimaryKeyConstraint("id"),
        )
        op.create_index("ix_stock_movements_listing_id", "stock_movements", ["listing_id"])

    if not sqlite:
        # Same protection as in 0001: Supabase's public REST API sees nothing.
        op.execute('ALTER TABLE "stock_movements" ENABLE ROW LEVEL SECURITY')


def downgrade() -> None:
    # Deliberately not implemented: a listing with several units, some sold,
    # has no equivalent in the previous version.
    raise NotImplementedError("Refusing to drop the stock. Restore a backup instead.")
