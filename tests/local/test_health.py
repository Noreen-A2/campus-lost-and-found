"""GET /health: 200 when PostgreSQL answers SELECT 1, 503 when it does not.

These tests replace the database session, so they need no running PostgreSQL
and no cloud credentials.
"""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy.exc import OperationalError

from app.database import get_db
from app.main import create_app


class _HealthyDB:
    def execute(self, *_args, **_kwargs):
        return None


class _DownDB:
    def execute(self, *_args, **_kwargs):
        raise OperationalError("SELECT 1", {}, Exception("connection refused"))


@pytest.fixture
def make_client():
    def _make(db):
        app = create_app()
        app.dependency_overrides[get_db] = lambda: db
        # Not used as a context manager, so the lifespan (init_db) does not run.
        return TestClient(app)

    return _make


def test_health_ok_when_db_up(make_client):
    response = make_client(_HealthyDB()).get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "db": "ok", "storage": "local"}


def test_health_503_when_db_down(make_client):
    response = make_client(_DownDB()).get("/health")
    assert response.status_code == 503
    assert response.json()["db"] == "unreachable"


def test_app_starts_when_mcp_enabled_without_agent(monkeypatch):
    from app.config import get_settings

    monkeypatch.setenv("MCP_ENABLED", "true")
    get_settings.cache_clear()
    try:
        app = create_app()
    finally:
        get_settings.cache_clear()
    assert "/health" in {route.path for route in app.routes}
