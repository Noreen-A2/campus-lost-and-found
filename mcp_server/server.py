import os
import logging
import httpx
import uvicorn

from typing import Literal
from mcp.server.fastmcp import FastMCP, Context
from auth import BearerAuthMiddleware


logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("campus-mcp")
logging.getLogger("httpx").setLevel(logging.WARNING)

API_BASE_URL = os.getenv(
    "APP_INTERNAL_URL",
    "http://app:8000"
)

mcp = FastMCP(
    "Campus Lost and Found",
    host="0.0.0.0",
    port=8001,
    stateless_http=True,
    json_response=True
)


async def api_request(
    ctx: Context,
    tool_name: str,
    method: str,
    path: str,
    **kwargs
):
    request = ctx.request_context.request

    headers = {
        "Authorization": request.headers["authorization"]
    }

    role = request.state.role

    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.request(
                method,
                f"{API_BASE_URL}/api/v1{path}",
                headers=headers,
                **kwargs
            )

        logger.info(
            "tool=%s caller=%s status=%s",
            tool_name,
            role,
            response.status_code
        )

        if response.status_code == 401:
            raise ValueError("401 Unauthorized")

        if response.status_code == 403:
            raise ValueError("403 Permission denied")

        if response.status_code == 404:
            raise ValueError("404 Report not found")

        if response.status_code == 422:
            raise ValueError("422 Invalid input")

        if response.is_error:
            raise ValueError("API request failed")

        return response.json()

    except httpx.RequestError:
        logger.error(
            "tool=%s caller=%s status=unavailable",
            tool_name,
            role
        )
        raise ValueError("Application API unavailable") from None


@mcp.tool()
async def search_reports(
    keyword: str,
    ctx: Context
) -> list[dict]:
    """Search lost and found reports by keyword."""

    return await api_request(
        ctx,
        "search_reports",
        "GET",
        "/reports",
        params={"keyword": keyword}
    )


@mcp.tool()
async def get_report_details(
    report_id: int,
    ctx: Context
) -> dict:
    """Retrieve details of a specific report."""

    return await api_request(
        ctx,
        "get_report_details",
        "GET",
        f"/reports/{report_id}"
    )


@mcp.tool()
async def create_report(
    title: str,
    description: str,
    location: str,
    report_type: Literal["lost", "found"],
    ctx: Context
) -> dict:
    """Create a new lost or found report."""

    data = {
        "title": title,
        "description": description,
        "location": location,
        "report_type": report_type
    }

    return await api_request(
        ctx,
        "create_report",
        "POST",
        "/reports",
        json=data
    )


@mcp.tool()
async def mark_report_claimed(
    report_id: int,
    ctx: Context
) -> dict:
    """Mark an authorized report as claimed."""

    return await api_request(
        ctx,
        "mark_report_claimed",
        "PATCH",
        f"/reports/{report_id}/claim"
    )


app = BearerAuthMiddleware(
    mcp.streamable_http_app()
)


if __name__ == "__main__":
    uvicorn.run(
        app,
        host="0.0.0.0",
        port=8001
    )