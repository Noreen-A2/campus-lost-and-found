from datetime import datetime, timezone

from sqlalchemy import CheckConstraint, Column, Date, DateTime, Integer, String, Text, func

from app.database import Base


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


class Report(Base):
    __tablename__ = "reports"
    __table_args__ = (
        CheckConstraint("report_type IN ('lost', 'found')", name="ck_reports_report_type"),
        CheckConstraint("status IN ('open', 'claimed')", name="ck_reports_status"),
    )

    id = Column(Integer, primary_key=True, autoincrement=True, index=True)
    report_type = Column(String(10), nullable=False, index=True)  # "lost" or "found"
    title = Column(String(120), nullable=False)
    description = Column(Text, nullable=False)
    campus_location = Column(String(100), nullable=False, index=True)
    item_date = Column(Date, nullable=False)
    contact_note = Column(String(200), nullable=True)

    # Nullable so MCP JSON reports without a photo upload work cleanly
    photo_s3_key = Column(String(255), nullable=True)
    photo_content_type = Column(String(50), nullable=True)

    edit_code_hash = Column(String(64), nullable=True)
    owner_id = Column(String(64), nullable=True, index=True)
    status = Column(
        String(16), nullable=False, default="open", server_default="open", index=True
    )  # "open" or "claimed"

    created_at = Column(
        DateTime(timezone=True), nullable=False, default=utc_now, server_default=func.now()
    )
    updated_at = Column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now,
        server_default=func.now(),
        onupdate=utc_now,
    )
