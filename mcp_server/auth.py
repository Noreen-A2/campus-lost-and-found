import json
import os
import secrets

from starlette.responses import JSONResponse


class BearerAuthMiddleware:

    def __init__(self, app):
        self.app = app

        self.tokens = json.loads(
            os.environ["API_TOKENS_JSON"]
        )

        allowed_roles = {
            "readonly",
            "student_a",
            "student_b",
            "coordinator"
        }

        if not isinstance(self.tokens, dict) or not self.tokens:
            raise ValueError("Invalid token configuration")

        for token, role in self.tokens.items():
            if not token or not token.isascii() or role not in allowed_roles:
                raise ValueError("Invalid token configuration")

    async def __call__(self, scope, receive, send):

        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        headers = dict(scope["headers"])

        authorization = headers.get(
            b"authorization", b""
        ).decode("latin-1")

        scheme, _, token = authorization.partition(" ")

        role = None

        if scheme.lower() == "bearer" and token.isascii():
            for valid_token, user_role in self.tokens.items():
                if secrets.compare_digest(token, valid_token):
                    role = user_role
                    break

        if role is None:
            response = JSONResponse(
                {"detail": "Unauthorized"},
                status_code=401,
                headers={"WWW-Authenticate": "Bearer"}
            )

            await response(scope, receive, send)
            return

        scope.setdefault("state", {})["role"] = role

        await self.app(scope, receive, send)