import hashlib
import hmac
import secrets
from datetime import date, datetime, timezone
from typing import Optional, Tuple
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from starlette.datastructures import UploadFile

from app.config import get_settings

CHUNK_SIZE = 64 * 1024  # 64 KB chunks
EDIT_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # omits 0/O and 1/I


def campus_today() -> date:
    """Today's date in the campus time zone (APP_TIMEZONE, default Africa/Cairo)."""
    try:
        tz = ZoneInfo(get_settings().app_timezone)
    except (ZoneInfoNotFoundError, ValueError):
        tz = timezone.utc
    return datetime.now(tz).date()


class UploadTooLargeError(ValueError):
    """Raised when an uploaded file exceeds MAX_UPLOAD_MB."""


class InvalidImageError(ValueError):
    """Raised when file bytes do not match JPEG or PNG magic signatures."""


def _format_size_limit(limit: int) -> str:
    if limit % (1024 * 1024) == 0:
        return f"{limit // (1024 * 1024)} MB"
    return f"{limit} bytes"


async def validate_and_read_image(
    upload: UploadFile,
    max_bytes: Optional[int] = None,
) -> Tuple[bytes, str]:
    limit = max_bytes if max_bytes is not None else get_settings().max_upload_bytes
    if limit <= 0:
        raise UploadTooLargeError("Upload size limit must be positive.")

    # Fail fast if multipart already knows the upload exceeds the limit
    reported_size = getattr(upload, "size", None)
    if reported_size is not None and reported_size > limit:
        raise UploadTooLargeError(
            f"Photo exceeds maximum allowed size of {_format_size_limit(limit)}."
        )

    buffer = bytearray()
    while True:
        chunk = await upload.read(CHUNK_SIZE)
        if not chunk:
            break
        if len(buffer) + len(chunk) > limit:
            raise UploadTooLargeError(
                f"Photo exceeds maximum allowed size of {_format_size_limit(limit)}."
            )
        buffer.extend(chunk)

    data = bytes(buffer)
    if data.startswith(b"\xff\xd8\xff"):
        return data, "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return data, "image/png"

    raise InvalidImageError("Only valid JPEG or PNG images are allowed.")


def generate_edit_code(length: int = 8) -> str:
    return "".join(secrets.choice(EDIT_CODE_ALPHABET) for _ in range(length))


def hash_edit_code(code: str) -> str:
    normalized = code.strip().upper()
    return hashlib.sha256(normalized.encode("utf-8")).hexdigest()


def verify_edit_code(submitted_code: str, stored_hash: Optional[str]) -> bool:
    if not submitted_code or not stored_hash:
        return False
    candidate_hash = hash_edit_code(submitted_code)
    return hmac.compare_digest(
        candidate_hash.encode("utf-8"),
        stored_hash.encode("utf-8"),
    )


def verify_claim_authorization(
    submitted_code: str,
    stored_hash: Optional[str],
    coordinator_code: Optional[str] = None,
) -> bool:
    if not submitted_code or not submitted_code.strip():
        return False
    if verify_edit_code(submitted_code, stored_hash):
        return True
    coord = (
        coordinator_code
        if coordinator_code is not None
        else get_settings().coordinator_code
    ).strip()
    if coord and hmac.compare_digest(
        submitted_code.strip().encode("utf-8"),
        coord.encode("utf-8"),
    ):
        return True
    return False
