import hashlib
import hmac
import secrets
from typing import Optional, Tuple

from fastapi import UploadFile

from app.config import get_settings

CHUNK_SIZE = 64 * 1024  # 64 KB chunks
EDIT_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # omits 0/O and 1/I


class UploadTooLargeError(ValueError):
    """Raised when an uploaded file exceeds MAX_UPLOAD_MB."""


class InvalidImageError(ValueError):
    """Raised when file bytes do not match JPEG or PNG magic signatures."""


async def validate_and_read_image(
    upload: UploadFile,
    max_bytes: Optional[int] = None,
) -> Tuple[bytes, str]:
    limit = max_bytes if max_bytes is not None else get_settings().max_upload_bytes
    buffer = bytearray()

    while True:
        chunk = await upload.read(CHUNK_SIZE)
        if not chunk:
            break
        buffer.extend(chunk)
        if len(buffer) > limit:
            raise UploadTooLargeError(
                f"Photo exceeds maximum allowed size of {limit // (1024 * 1024)} MB."
            )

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
    return hmac.compare_digest(candidate_hash, stored_hash)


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
    if coord and hmac.compare_digest(submitted_code.strip(), coord):
        return True
    return False
