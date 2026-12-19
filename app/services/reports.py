from datetime import date, datetime, timezone
from typing import List, Optional, Tuple

from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.models import Report
from app.storage import PhotoNotFoundError, StorageBackend
from app.validation import (
    campus_today,
    generate_edit_code,
    hash_edit_code,
    verify_claim_authorization,
    verify_edit_code,
)

ALLOWED_REPORT_TYPES = {"lost", "found"}
ALLOWED_STATUS_FILTERS = {"open", "claimed", "all"}


class ReportNotFoundError(LookupError):
    """Raised when a report ID does not exist."""


class ReportValidationError(ValueError):
    """Raised when report input fields fail validation."""


class UnauthorizedActionError(PermissionError):
    """Raised when an edit code or coordinator code is invalid."""


def _clean_required(value: str, field_name: str, max_len: int) -> str:
    cleaned = (value or "").strip()
    if not cleaned:
        raise ReportValidationError(f"{field_name} is required.")
    if len(cleaned) > max_len:
        raise ReportValidationError(f"{field_name} must be at most {max_len} characters.")
    return cleaned


def list_reports(
    db: Session,
    *,
    q: Optional[str] = None,
    location: Optional[str] = None,
    report_type: Optional[str] = None,
    status: str = "open",
) -> List[Report]:
    query = db.query(Report)

    status_clean = (status or "open").strip().lower()
    if status_clean not in ALLOWED_STATUS_FILTERS:
        status_clean = "open"
    if status_clean != "all":
        query = query.filter(Report.status == status_clean)

    if report_type:
        rt_clean = report_type.strip().lower()
        if rt_clean in ALLOWED_REPORT_TYPES:
            query = query.filter(Report.report_type == rt_clean)

    if location and location.strip():
        loc_pattern = f"%{location.strip()}%"
        query = query.filter(Report.campus_location.ilike(loc_pattern))

    if q and q.strip():
        q_pattern = f"%{q.strip()}%"
        query = query.filter(
            or_(
                Report.title.ilike(q_pattern),
                Report.description.ilike(q_pattern),
            )
        )

    return query.order_by(Report.created_at.desc(), Report.id.desc()).all()


def get_report(db: Session, report_id: int) -> Report:
    report = db.query(Report).filter(Report.id == report_id).first()
    if report is None:
        raise ReportNotFoundError(f"Report {report_id} not found.")
    return report


def create_report(
    db: Session,
    *,
    report_type: str,
    title: str,
    description: str,
    campus_location: str,
    item_date: date,
    contact_note: Optional[str] = None,
    photo_bytes: Optional[bytes] = None,
    photo_content_type: Optional[str] = None,
    storage: Optional[StorageBackend] = None,
    owner_id: Optional[str] = None,
    generate_code: bool = True,
) -> Tuple[Report, Optional[str]]:
    rt_clean = (report_type or "").strip().lower()
    if rt_clean not in ALLOWED_REPORT_TYPES:
        raise ReportValidationError("report_type must be 'lost' or 'found'.")

    title_clean = _clean_required(title, "Title", 120)
    desc_clean = _clean_required(description, "Description", 2000)
    loc_clean = _clean_required(campus_location, "Campus location", 100)

    if item_date is None:
        raise ReportValidationError("Date is required.")
    if item_date > campus_today():
        raise ReportValidationError("Date cannot be in the future.")

    note_clean: Optional[str] = None
    if contact_note and contact_note.strip():
        note_clean = contact_note.strip()
        if len(note_clean) > 200:
            raise ReportValidationError("Contact note must be at most 200 characters.")

    plain_edit_code: Optional[str] = generate_edit_code() if generate_code else None
    code_hash = hash_edit_code(plain_edit_code) if plain_edit_code else None

    report = Report(
        report_type=rt_clean,
        title=title_clean,
        description=desc_clean,
        campus_location=loc_clean,
        item_date=item_date,
        contact_note=note_clean,
        edit_code_hash=code_hash,
        owner_id=owner_id,
        status="open",
    )

    try:
        db.add(report)
        db.flush()  # Assigns report.id before uploading photo

        if photo_bytes is not None:
            if storage is None or not photo_content_type:
                raise ReportValidationError("Storage backend and photo content type are required.")
            key = f"reports/{report.id}/photo"
            storage.upload_photo(key, photo_bytes, photo_content_type)
            report.photo_s3_key = key
            report.photo_content_type = photo_content_type

        db.commit()
        db.refresh(report)
    except Exception:
        db.rollback()
        raise

    return report, plain_edit_code


def get_report_photo(
    db: Session,
    report_id: int,
    storage: StorageBackend,
) -> Tuple[bytes, str]:
    report = get_report(db, report_id)
    if not report.photo_s3_key:
        raise PhotoNotFoundError(f"Report {report_id} has no photo.")
    data, content_type = storage.get_photo(report.photo_s3_key)
    return data, report.photo_content_type or content_type


def replace_report_photo(
    db: Session,
    report_id: int,
    *,
    edit_code: str,
    photo_bytes: bytes,
    photo_content_type: str,
    storage: StorageBackend,
) -> Report:
    report = get_report(db, report_id)
    if not verify_edit_code(edit_code, report.edit_code_hash):
        raise UnauthorizedActionError("Invalid edit code.")

    # Deterministic same-key overwrite triggers S3 versioning automatically
    key = report.photo_s3_key or f"reports/{report.id}/photo"
    storage.upload_photo(key, photo_bytes, photo_content_type)

    report.photo_s3_key = key
    report.photo_content_type = photo_content_type
    report.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(report)
    return report


def claim_report(
    db: Session,
    report_id: int,
    *,
    auth_code: Optional[str] = None,
    bypass_code_check: bool = False,
) -> Report:
    report = get_report(db, report_id)
    if not bypass_code_check:
        if not verify_claim_authorization(auth_code or "", report.edit_code_hash):
            raise UnauthorizedActionError("Invalid edit code or coordinator code.")

    report.status = "claimed"
    report.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(report)
    return report


def generate_report_temp_url(
    db: Session,
    report_id: int,
    *,
    auth_code: str,
    storage: StorageBackend,
    expires_in: int = 300,
) -> str:
    report = get_report(db, report_id)
    if not verify_claim_authorization(auth_code, report.edit_code_hash):
        raise UnauthorizedActionError("Invalid edit code or coordinator code.")
    if not report.photo_s3_key:
        raise PhotoNotFoundError(f"Report {report_id} has no photo.")
    return storage.generate_temp_url(report.photo_s3_key, expires_in=expires_in)
