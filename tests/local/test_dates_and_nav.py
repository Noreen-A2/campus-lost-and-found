"""Future-date rejection (form, service, MCP) and the MCP-only nav button."""

import asyncio
import importlib
import json
import sys
from datetime import date, datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from app.config import get_settings
from app.database import get_db
from app.main import create_app
from app.services.reports import ReportValidationError, create_report
from app.validation import campus_today

ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture
def make_app(monkeypatch):
    def make(**env):
        for key, value in env.items():
            monkeypatch.setenv(key, value)
        get_settings.cache_clear()
        app = create_app()
        app.dependency_overrides[get_db] = lambda: None  # validation fails before DB use
        return TestClient(app)

    yield make
    get_settings.cache_clear()


def _tomorrow() -> date:
    return campus_today() + timedelta(days=1)


def test_campus_today_uses_cairo_by_default(monkeypatch):
    monkeypatch.delenv("APP_TIMEZONE", raising=False)
    get_settings.cache_clear()
    try:
        assert campus_today() == datetime.now(ZoneInfo("Africa/Cairo")).date()
    finally:
        get_settings.cache_clear()


def test_campus_today_falls_back_to_utc_for_unknown_zone(monkeypatch):
    monkeypatch.setenv("APP_TIMEZONE", "Not/AZone")
    get_settings.cache_clear()
    try:
        assert campus_today() == datetime.now(ZoneInfo("UTC")).date()
    finally:
        get_settings.cache_clear()


def test_service_rejects_future_date_before_touching_db():
    with pytest.raises(ReportValidationError, match="future"):
        create_report(
            None,
            report_type="lost",
            title="Synthetic",
            description="Synthetic",
            campus_location="Library",
            item_date=_tomorrow(),
        )


def test_form_rejects_future_date(make_app):
    client = make_app(MCP_ENABLED="false")
    response = client.post(
        "/submit",
        data={
            "report_type": "lost",
            "title": "Synthetic",
            "description": "Synthetic",
            "campus_location": "Library",
            "item_date": _tomorrow().isoformat(),
        },
    )
    assert response.status_code == 400
    assert "Date cannot be in the future." in response.text


def test_form_date_input_has_max_today(make_app):
    html = make_app(MCP_ENABLED="false").get("/submit").text
    assert f'max="{campus_today().isoformat()}"' in html


def test_nav_shows_assistant_only_when_mcp_enabled(make_app):
    off = make_app(MCP_ENABLED="false").get("/submit").text
    assert 'href="/assistant"' not in off

    on = make_app(MCP_ENABLED="true", API_TOKENS_JSON="{}").get("/submit").text
    assert 'href="/assistant"' in on and "AI Assistant" in on


def test_assistant_page_links_back_to_browse(make_app):
    page = make_app(MCP_ENABLED="true", API_TOKENS_JSON="{}").get("/assistant").text
    assert 'href="/"' in page
    assert "CLIENT_TIMEOUT_MS" in page and "Thinking..." in page


# ------------------------------------------------------------- MCP server


@pytest.fixture
def mcp_server_module(monkeypatch):
    monkeypatch.setenv("API_TOKENS_JSON", json.dumps({"tok-test": "student_a"}))
    monkeypatch.syspath_prepend(str(ROOT / "mcp_server"))
    for name in ("server", "auth"):
        sys.modules.pop(name, None)
    module = importlib.import_module("server")
    yield module
    for name in ("server", "auth"):
        sys.modules.pop(name, None)


def test_mcp_create_report_rejects_future_date_without_api_call(mcp_server_module, monkeypatch):
    calls = []

    async def fake_api_request(*args, **kwargs):
        calls.append(kwargs)
        return {"id": 1}

    monkeypatch.setattr(mcp_server_module, "api_request", fake_api_request)

    with pytest.raises(ValueError, match="in the future"):
        asyncio.run(mcp_server_module.create_report(
            title="Synthetic", description="Synthetic", campus_location="Library",
            item_date=mcp_server_module.campus_today() + timedelta(days=1),
            report_type="lost", ctx=None,
        ))
    assert calls == []

    asyncio.run(mcp_server_module.create_report(
        title="Synthetic", description="Synthetic", campus_location="Library",
        item_date=mcp_server_module.campus_today(), report_type="lost", ctx=None,
    ))
    assert calls[0]["json"]["item_date"] == mcp_server_module.campus_today().isoformat()


def test_mcp_tool_error_reaches_client_as_is_error(mcp_server_module):
    async def run():
        return await mcp_server_module.mcp.call_tool("create_report", {
            "title": "Synthetic", "description": "Synthetic", "campus_location": "Library",
            "item_date": (mcp_server_module.campus_today() + timedelta(days=2)).isoformat(),
            "report_type": "lost",
        })

    from mcp.server.fastmcp.exceptions import ToolError

    with pytest.raises(ToolError, match="in the future"):
        asyncio.run(run())
