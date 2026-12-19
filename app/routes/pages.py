from datetime import date
from pathlib import Path
from typing import Optional, Tuple, Union

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Request, Response, UploadFile, status
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy.orm import Session
from starlette.datastructures import UploadFile as StarletteUploadFile

from app.database import get_db
from app.services.reports import (
    ReportNotFoundError,
    ReportValidationError,
    UnauthorizedActionError,
    claim_report,
    create_report,
    generate_report_temp_url,
    get_report,
    get_report_photo,
    list_reports,
    replace_report_photo,
)
from app.storage import PhotoNotFoundError, StorageBackend, get_storage
from app.config import get_settings
from app.validation import (
    InvalidImageError,
    UploadTooLargeError,
    campus_today,
    validate_and_read_image,
)

router = APIRouter(tags=["reports"])
templates = Jinja2Templates(directory=str(Path(__file__).resolve().parent.parent / "templates"))
# Callables so tests and settings changes are picked up per request.
templates.env.globals["mcp_enabled"] = lambda: get_settings().mcp_enabled
templates.env.globals["campus_today"] = lambda: campus_today().isoformat()


def _wants_html(request: Request) -> bool:
    accept = request.headers.get("accept", "")
    return "text/html" in accept and "application/json" not in accept


async def _read_optional_photo(
    photo: Optional[Union[UploadFile, str]],
) -> Tuple[Optional[bytes], Optional[str]]:
    if not isinstance(photo, StarletteUploadFile):
        return None, None
    if not photo.filename:
        peek = await photo.read(1)
        if not peek:
            return None, None
        await photo.seek(0)
    return await validate_and_read_image(photo)


@router.get("/", response_class=HTMLResponse)
def browse_reports(
    request: Request,
    q: Optional[str] = Query(None),
    location: Optional[str] = Query(None),
    report_type: Optional[str] = Query(None, alias="type"),
    status_filter: str = Query("open", alias="status"),
    db: Session = Depends(get_db),
):
    reports = list_reports(
        db,
        q=q,
        location=location,
        report_type=report_type,
        status=status_filter,
    )
    return templates.TemplateResponse(
        request=request,
        name="index.html",
        context={
            "reports": reports,
            "q": q or "",
            "location": location or "",
            "report_type": report_type or "",
            "status": status_filter,
        },
    )


@router.get("/submit", response_class=HTMLResponse)
def submit_page(request: Request):
    return templates.TemplateResponse(
        request=request,
        name="submit.html",
        context={"error": None, "report": None, "edit_code": None},
    )


@router.post("/submit", response_class=HTMLResponse)
async def submit_report(
    request: Request,
    report_type: str = Form(...),
    title: str = Form(...),
    description: str = Form(...),
    campus_location: str = Form(...),
    item_date: date = Form(...),
    contact_note: Optional[str] = Form(None),
    photo: Optional[Union[UploadFile, str]] = File(None),
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
):
    try:
        photo_bytes, photo_content_type = await _read_optional_photo(photo)
    except UploadTooLargeError as exc:
        return templates.TemplateResponse(
            request=request,
            name="submit.html",
            context={"error": str(exc), "report": None, "edit_code": None},
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
        )
    except InvalidImageError as exc:
        return templates.TemplateResponse(
            request=request,
            name="submit.html",
            context={"error": str(exc), "report": None, "edit_code": None},
            status_code=status.HTTP_400_BAD_REQUEST,
        )

    try:
        report, plain_edit_code = create_report(
            db,
            report_type=report_type,
            title=title,
            description=description,
            campus_location=campus_location,
            item_date=item_date,
            contact_note=contact_note,
            photo_bytes=photo_bytes,
            photo_content_type=photo_content_type,
            storage=storage,
        )
    except ReportValidationError as exc:
        return templates.TemplateResponse(
            request=request,
            name="submit.html",
            context={"error": str(exc), "report": None, "edit_code": None},
            status_code=status.HTTP_400_BAD_REQUEST,
        )

    return templates.TemplateResponse(
        request=request,
        name="submit.html",
        context={"error": None, "report": report, "edit_code": plain_edit_code},
        status_code=status.HTTP_201_CREATED,
    )


@router.get("/reports/{report_id}", response_class=HTMLResponse)
def report_detail(
    request: Request,
    report_id: int,
    db: Session = Depends(get_db),
):
    try:
        report = get_report(db, report_id)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    return templates.TemplateResponse(
        request=request,
        name="detail.html",
        context={"report": report, "message": None, "error": None},
    )


@router.get("/reports/{report_id}/photo")
def serve_report_photo(
    report_id: int,
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
) -> Response:
    try:
        data, content_type = get_report_photo(db, report_id, storage)
    except (ReportNotFoundError, PhotoNotFoundError) as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc

    return Response(
        content=data,
        media_type=content_type,
        headers={"Cache-Control": "no-store"},
    )


@router.post("/reports/{report_id}/photo")
async def update_report_photo(
    request: Request,
    report_id: int,
    edit_code: str = Form(...),
    photo: UploadFile = File(...),
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
):
    try:
        report = get_report(db, report_id)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc

    try:
        photo_bytes, photo_content_type = await validate_and_read_image(photo)
    except UploadTooLargeError as exc:
        if _wants_html(request):
            return templates.TemplateResponse(
                request=request,
                name="detail.html",
                context={"report": report, "message": None, "error": str(exc)},
                status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            )
        raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail=str(exc)) from exc
    except InvalidImageError as exc:
        if _wants_html(request):
            return templates.TemplateResponse(
                request=request,
                name="detail.html",
                context={"report": report, "message": None, "error": str(exc)},
                status_code=status.HTTP_400_BAD_REQUEST,
            )
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    try:
        report = replace_report_photo(
            db,
            report_id,
            edit_code=edit_code,
            photo_bytes=photo_bytes,
            photo_content_type=photo_content_type,
            storage=storage,
        )
    except UnauthorizedActionError as exc:
        if _wants_html(request):
            return templates.TemplateResponse(
                request=request,
                name="detail.html",
                context={"report": report, "message": None, "error": str(exc)},
                status_code=status.HTTP_403_FORBIDDEN,
            )
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc

    if _wants_html(request):
        return templates.TemplateResponse(
            request=request,
            name="detail.html",
            context={"report": report, "message": "Photo replaced successfully.", "error": None},
            status_code=status.HTTP_200_OK,
        )

    return {
        "id": report.id,
        "photo_s3_key": report.photo_s3_key,
        "photo_content_type": report.photo_content_type,
        "message": "Photo replaced successfully.",
    }


@router.post("/reports/{report_id}/claim")
def close_report(
    request: Request,
    report_id: int,
    edit_code: str = Form(...),
    db: Session = Depends(get_db),
):
    try:
        report = get_report(db, report_id)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc

    try:
        report = claim_report(db, report_id, auth_code=edit_code)
    except UnauthorizedActionError as exc:
        if _wants_html(request):
            return templates.TemplateResponse(
                request=request,
                name="detail.html",
                context={"report": report, "message": None, "error": str(exc)},
                status_code=status.HTTP_403_FORBIDDEN,
            )
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc

    if _wants_html(request):
        return templates.TemplateResponse(
            request=request,
            name="detail.html",
            context={"report": report, "message": "Report marked as claimed.", "error": None},
            status_code=status.HTTP_200_OK,
        )

    return {
        "id": report.id,
        "status": report.status,
        "message": "Report marked as claimed.",
    }


@router.post("/reports/{report_id}/temp-url")
def create_temp_photo_url(
    report_id: int,
    edit_code: str = Form(..., description="Report edit code or coordinator code"),
    expires_in: int = Form(300, ge=60, le=900),
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
):
    try:
        url = generate_report_temp_url(
            db,
            report_id,
            auth_code=edit_code,
            storage=storage,
            expires_in=expires_in,
        )
    except (ReportNotFoundError, PhotoNotFoundError) as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    except UnauthorizedActionError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc

    return {
        "report_id": report_id,
        "url": url,
        "expires_in": expires_in,
    }
