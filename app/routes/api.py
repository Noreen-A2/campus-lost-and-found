from datetime import date
from typing import Any, Dict, List, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.auth import AuthPrincipal, get_current_principal, require_write_principal
from app.database import get_db
from app.models import Report
from app.services.reports import (
    ReportNotFoundError,
    ReportValidationError,
    claim_report,
    create_report,
    get_report,
    list_reports,
)

router = APIRouter(prefix="/api/v1", tags=["api-v1"])


class ReportCreatePayload(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    report_type: Literal["lost", "found"]
    title: str = Field(..., min_length=1, max_length=120)
    description: str = Field(..., min_length=1, max_length=2000)
    campus_location: str = Field(..., min_length=1, max_length=100)
    item_date: date
    contact_note: Optional[str] = Field(default=None, max_length=200)


def _serialize_report(report: Report, *, redact_sensitive: bool) -> Dict[str, Any]:
    payload: Dict[str, Any] = {
        "id": report.id,
        "report_type": report.report_type,
        "title": report.title,
        "description": report.description,
        "campus_location": report.campus_location,
        "item_date": report.item_date.isoformat(),
        "status": report.status,
        "has_photo": bool(report.photo_s3_key),
        "photo_url": f"/reports/{report.id}/photo" if report.photo_s3_key else None,
        "created_at": report.created_at.isoformat() if report.created_at else None,
        "updated_at": report.updated_at.isoformat() if report.updated_at else None,
    }
    if not redact_sensitive:
        payload["owner_id"] = report.owner_id
        payload["contact_note"] = report.contact_note
    return payload


@router.get("/reports")
def api_list_reports(
    q: Optional[str] = Query(default=None, max_length=200),
    location: Optional[str] = Query(default=None, max_length=100),
    type_filter: Optional[Literal["lost", "found"]] = Query(default=None, alias="type"),
    report_type: Optional[Literal["lost", "found"]] = Query(default=None),
    status_filter: Literal["open", "claimed", "all"] = Query(default="open", alias="status"),
    db: Session = Depends(get_db),
    principal: AuthPrincipal = Depends(get_current_principal),
) -> List[Dict[str, Any]]:
    if type_filter and report_type and type_filter != report_type:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Conflicting type and report_type query parameters.",
        )
    effective_type = type_filter or report_type
    reports = list_reports(
        db,
        q=q,
        location=location,
        report_type=effective_type,
        status=status_filter,
    )
    return [
        _serialize_report(report, redact_sensitive=principal.is_readonly)
        for report in reports
    ]


@router.get("/reports/{report_id}")
def api_get_report(
    report_id: int,
    db: Session = Depends(get_db),
    principal: AuthPrincipal = Depends(get_current_principal),
) -> Dict[str, Any]:
    try:
        report = get_report(db, report_id)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    return _serialize_report(report, redact_sensitive=principal.is_readonly)


@router.post("/reports", status_code=status.HTTP_201_CREATED)
def api_create_report(
    body: ReportCreatePayload,
    db: Session = Depends(get_db),
    principal: AuthPrincipal = Depends(require_write_principal),
) -> Dict[str, Any]:
    try:
        report, _ = create_report(
            db,
            report_type=body.report_type,
            title=body.title,
            description=body.description,
            campus_location=body.campus_location,
            item_date=body.item_date,
            contact_note=body.contact_note,
            owner_id=principal.user_id,
            generate_code=False,
        )
    except ReportValidationError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=str(exc),
        ) from exc
    return _serialize_report(report, redact_sensitive=False)


@router.post("/reports/{report_id}/claim")
def api_claim_report(
    report_id: int,
    db: Session = Depends(get_db),
    principal: AuthPrincipal = Depends(require_write_principal),
) -> Dict[str, Any]:
    try:
        report = get_report(db, report_id)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc

    if not principal.is_coordinator and report.owner_id != principal.user_id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only the report owner or a coordinator can claim this report.",
        )

    updated = claim_report(db, report_id, bypass_code_check=True)
    return _serialize_report(updated, redact_sensitive=False)
