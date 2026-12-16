from datetime import datetime, timezone

from sqlalchemy import Column, Date, DateTime, Integer, String, Text

from app.database import Base


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


class Report(Base):
    __tablename__ = "reports"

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
    status = Column(String(16), nullable=False, default="open", index=True)  # "open" or "claimed"

    created_at = Column(DateTime(timezone=True), nullable=False, default=utc_now)
    updated_at = Column(DateTime(timezone=True), nullable=False, default=utc_now, onupdate=utc_now)
