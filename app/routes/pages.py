from datetime import date
from typing import Optional, Union

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, Response, UploadFile, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.services.reports import (
    ReportNotFoundError,
    ReportValidationError,
    UnauthorizedActionError,
    claim_report,
    create_report,
    generate_report_temp_url,
    get_report_photo,
    replace_report_photo,
)
from app.storage import PhotoNotFoundError, StorageBackend, get_storage
from app.validation import (
    InvalidImageError,
    UploadTooLargeError,
    validate_and_read_image,
)

router = APIRouter(tags=["reports"])


@router.post("/reports", status_code=status.HTTP_201_CREATED)
async def submit_report(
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
    photo_bytes: Optional[bytes] = None
    photo_content_type: Optional[str] = None

    if isinstance(photo, UploadFile) and photo.filename:
        try:
            photo_bytes, photo_content_type = await validate_and_read_image(photo)
        except UploadTooLargeError as exc:
            raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail=str(exc)) from exc
        except InvalidImageError as exc:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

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
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc

    return {
        "id": report.id,
        "status": report.status,
        "photo_s3_key": report.photo_s3_key,
        "edit_code": plain_edit_code,
    }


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
    report_id: int,
    edit_code: str = Form(...),
    photo: UploadFile = File(...),
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
):
    try:
        photo_bytes, photo_content_type = await validate_and_read_image(photo)
    except UploadTooLargeError as exc:
        raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail=str(exc)) from exc
    except InvalidImageError as exc:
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
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    except UnauthorizedActionError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc

    return {
        "id": report.id,
        "photo_s3_key": report.photo_s3_key,
        "photo_content_type": report.photo_content_type,
        "message": "Photo replaced successfully.",
    }


@router.post("/reports/{report_id}/claim")
def close_report(
    report_id: int,
    edit_code: str = Form(...),
    db: Session = Depends(get_db),
):
    try:
        report = claim_report(db, report_id, auth_code=edit_code)
    except ReportNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(exc)) from exc
    except UnauthorizedActionError as exc:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=str(exc)) from exc

    return {
        "id": report.id,
        "status": report.status,
        "message": "Report marked as claimed.",
    }


@router.get("/reports/{report_id}/temp-url")
def get_temp_photo_url(
    report_id: int,
    code: str = Query(..., description="Report edit code or coordinator code"),
    expires_in: int = Query(300, ge=60, le=900),
    db: Session = Depends(get_db),
    storage: StorageBackend = Depends(get_storage),
):
    try:
        url = generate_report_temp_url(
            db,
            report_id,
            auth_code=code,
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
