"""ORM models of the moderators' decisions and of the appeals against them."""

from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, String, event
from sqlalchemy.orm import Mapped, mapped_column

from app.core.clock import utcnow
from app.database import Base


class ModerationActionRecord(Base):
    """One decision, who took it and why: the audit log. Rows are only ever
    added; the application and, on PostgreSQL, the database refuse the rest."""

    __tablename__ = "moderation_actions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    moderator_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False)
    report_id: Mapped[int | None] = mapped_column(ForeignKey("reports.id"), index=True)
    # The appeal this decision answers (no foreign key: an appeal already
    # refers to the decision it is about).
    appeal_id: Mapped[int | None] = mapped_column(Integer)
    # The person and the listing the decision is about.
    user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True)
    listing_id: Mapped[int | None] = mapped_column(ForeignKey("listings.id"))
    # review, flag, dismiss, resolve, warn, remove_listing, restore_listing,
    # restrict, suspend, disable, reinstate, reject_appeal
    action: Mapped[str] = mapped_column(String(24), nullable=False)
    # The rule that was broken, told to the person (see ReasonCode).
    reason: Mapped[str] = mapped_column(String(32), nullable=False, default="", server_default="")
    # For the moderators only.
    note: Mapped[str] = mapped_column(String(1000), nullable=False, default="")
    # Of what the decision changed: the account, the listing or the report.
    previous_status: Mapped[str] = mapped_column(String(24), nullable=False, default="", server_default="")
    new_status: Mapped[str] = mapped_column(String(24), nullable=False, default="", server_default="")
    until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)


class AppealRecord(Base):
    """A person asks for a decision about them to be looked at again. One
    appeal for each decision. It changes nothing until the owner answers."""

    __tablename__ = "appeals"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    action_id: Mapped[int] = mapped_column(ForeignKey("moderation_actions.id"), nullable=False, unique=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    message: Mapped[str] = mapped_column(String(1000), nullable=False)
    # submitted, under_review, accepted, rejected
    status: Mapped[str] = mapped_column(String(16), nullable=False, default="submitted", index=True)
    # Told to the person.
    answer: Mapped[str] = mapped_column(String(1000), nullable=False, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    decided_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


@event.listens_for(ModerationActionRecord, "before_update")
@event.listens_for(ModerationActionRecord, "before_delete")
def _append_only(_mapper, _connection, _target) -> None:
    raise RuntimeError("The moderation history cannot be changed.")
