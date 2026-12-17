import hmac
import json
import logging
from dataclasses import dataclass
from typing import Dict, Optional

from fastapi import Depends, Header, HTTPException, status

from app.config import get_settings

logger = logging.getLogger(__name__)

ALLOWED_ROLES = {"readonly", "student_a", "student_b", "coordinator"}
WRITE_ROLES = {"student_a", "student_b", "coordinator"}


@dataclass(frozen=True)
class AuthPrincipal:
    user_id: str
    role: str

    @property
    def is_readonly(self) -> bool:
        return self.role == "readonly"

    @property
    def is_coordinator(self) -> bool:
        return self.role == "coordinator"


def _load_token_map() -> Dict[str, str]:
    raw = (get_settings().api_tokens_json or "").strip()
    if not raw:
        return {}
    try:
        parsed = json.loads(raw)
    except json.JSONDecodeError:
        logger.warning("API_TOKENS_JSON is not valid JSON; failing closed.")
        return {}
    if not isinstance(parsed, dict):
        logger.warning("API_TOKENS_JSON must be a JSON object; failing closed.")
        return {}

    valid_tokens: Dict[str, str] = {}
    for token, role in parsed.items():
        if not isinstance(token, str) or not isinstance(role, str):
            continue
        clean_token = token.strip()
        clean_role = role.strip().lower()
        if clean_token and clean_role in ALLOWED_ROLES:
            valid_tokens[clean_token] = clean_role
    return valid_tokens


def _unauthorized() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Missing or invalid Bearer token.",
        headers={"WWW-Authenticate": "Bearer"},
    )


def get_current_principal(
    authorization: Optional[str] = Header(default=None),
) -> AuthPrincipal:
    if not authorization:
        raise _unauthorized()

    parts = authorization.strip().split(None, 1)
    if len(parts) != 2 or parts[0].lower() != "bearer":
        raise _unauthorized()

    submitted_bytes = parts[1].strip().encode("utf-8")
    if not submitted_bytes:
        raise _unauthorized()

    matched_role: Optional[str] = None
    for stored_token, role in _load_token_map().items():
        if hmac.compare_digest(submitted_bytes, stored_token.encode("utf-8")):
            matched_role = role

    if matched_role is None:
        raise _unauthorized()

    return AuthPrincipal(user_id=matched_role, role=matched_role)


def require_write_principal(
    principal: AuthPrincipal = Depends(get_current_principal),
) -> AuthPrincipal:
    if principal.role not in WRITE_ROLES:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Read-only tokens cannot modify reports.",
        )
    return principal
