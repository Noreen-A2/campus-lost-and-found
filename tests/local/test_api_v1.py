import json
import re
from io import BytesIO

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.auth import get_current_principal
from app.config import get_settings
from app.main import create_app
from app.storage import LocalStorage, get_storage

TEST_TOKENS = {
    "tok-readonly-test": "readonly",
    "tok-student-a-test": "student_a",
    "tok-student-b-test": "student_b",
    "tok-coordinator-test": "coordinator",
}


def _auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def api_client(monkeypatch, tmp_path):
    monkeypatch.setenv("MCP_ENABLED", "true")
    monkeypatch.setenv("API_TOKENS_JSON", json.dumps(TEST_TOKENS))
    get_settings.cache_clear()

    app = create_app()
    storage = LocalStorage(str(tmp_path))
    app.dependency_overrides[get_storage] = lambda: storage
    with TestClient(app) as client:
        yield client
    app.dependency_overrides.clear()
    get_settings.cache_clear()


def test_api_v1_not_mounted_when_mcp_disabled(monkeypatch):
    monkeypatch.setenv("MCP_ENABLED", "false")
    monkeypatch.setenv("API_TOKENS_JSON", json.dumps(TEST_TOKENS))
    get_settings.cache_clear()
    try:
        app = create_app()
        with TestClient(app) as client:
            res = client.get("/api/v1/reports", headers=_auth("tok-student-a-test"))
            assert res.status_code == 404
    finally:
        get_settings.cache_clear()


def test_t1_missing_invalid_non_ascii_and_malformed_tokens_return_401(api_client, monkeypatch):
    # No header -> 401
    assert api_client.get("/api/v1/reports").status_code == 401
    assert api_client.get("/api/v1/reports/1").status_code == 401
    assert api_client.post("/api/v1/reports", json={}).status_code == 401
    assert api_client.post("/api/v1/reports/1/claim").status_code == 401

    # Non-Bearer scheme & blank Bearer token -> 401
    assert (
        api_client.get("/api/v1/reports", headers={"Authorization": "Basic dXNlcjpwYXNz"}).status_code
        == 401
    )
    assert api_client.get("/api/v1/reports", headers={"Authorization": "Bearer   "}).status_code == 401

    # Wrong token -> 401 and token never echoed in body
    wrong = api_client.get("/api/v1/reports", headers=_auth("secret-wrong-token"))
    assert wrong.status_code == 401
    assert "secret-wrong-token" not in wrong.text

    # Non-ASCII token handled safely by auth dependency -> 401 (never TypeError/500)
    with pytest.raises(HTTPException) as exc_info:
        get_current_principal("Bearer توكن-خطأ")
    assert exc_info.value.status_code == 401

    # Malformed API_TOKENS_JSON fails closed with 401
    monkeypatch.setenv("API_TOKENS_JSON", "{not-valid-json")
    get_settings.cache_clear()
    assert api_client.get("/api/v1/reports", headers=_auth("tok-student-a-test")).status_code == 401


def test_t2_role_scopes_and_cross_user_ownership(api_client):
    payload = {
        "report_type": "lost",
        "title": "API Scope Test Umbrella",
        "description": "Black umbrella left in Library",
        "campus_location": "Main Library",
        "item_date": "2026-12-17",
        "contact_note": "Room 204 synthetic",
    }

    # readonly cannot create -> 403
    assert api_client.post("/api/v1/reports", headers=_auth("tok-readonly-test"), json=payload).status_code == 403

    # student_a creates -> 201 with owner_id=student_a
    created = api_client.post("/api/v1/reports", headers=_auth("tok-student-a-test"), json=payload)
    assert created.status_code == 201
    body = created.json()
    report_id = body["id"]
    assert body["owner_id"] == "student_a"
    assert body["status"] == "open"
    assert "edit_code_hash" not in body

    # readonly cannot claim -> 403
    assert api_client.post(f"/api/v1/reports/{report_id}/claim", headers=_auth("tok-readonly-test")).status_code == 403

    # student_b cannot claim student_a's report -> 403
    assert api_client.post(f"/api/v1/reports/{report_id}/claim", headers=_auth("tok-student-b-test")).status_code == 403

    # student_a can claim their own report -> 200
    own_claim = api_client.post(f"/api/v1/reports/{report_id}/claim", headers=_auth("tok-student-a-test"))
    assert own_claim.status_code == 200
    assert own_claim.json()["status"] == "claimed"

    # coordinator can claim another student's report -> 200
    created_2 = api_client.post(
        "/api/v1/reports",
        headers=_auth("tok-student-a-test"),
        json={**payload, "title": "Coordinator Claim Target"},
    )
    assert created_2.status_code == 201
    report_id_2 = created_2.json()["id"]
    coord_claim = api_client.post(
        f"/api/v1/reports/{report_id_2}/claim",
        headers=_auth("tok-coordinator-test"),
    )
    assert coord_claim.status_code == 200
    assert coord_claim.json()["status"] == "claimed"

    # Web-submitted report (owner_id=None): student_a -> 403, coordinator -> 200
    web_res = api_client.post(
        "/submit",
        data={
            "report_type": "found",
            "title": "Web Submitted Watch",
            "description": "Found in Cafeteria",
            "campus_location": "Cafeteria",
            "item_date": "2026-12-17",
        },
        files={"photo": ("", BytesIO(b""), "application/octet-stream")},
    )
    assert web_res.status_code == 201
    web_id = int(re.search(r"Report #(\d+) created!", web_res.text).group(1))
    assert api_client.post(f"/api/v1/reports/{web_id}/claim", headers=_auth("tok-student-a-test")).status_code == 403
    assert api_client.post(f"/api/v1/reports/{web_id}/claim", headers=_auth("tok-coordinator-test")).status_code == 200


def test_t3_readonly_redacts_contact_note_and_owner_id_while_other_roles_see_them(api_client):
    created = api_client.post(
        "/api/v1/reports",
        headers=_auth("tok-student-a-test"),
        json={
            "report_type": "found",
            "title": "Redaction Check Bottle",
            "description": "Steel water bottle",
            "campus_location": "Gym",
            "item_date": "2026-12-17",
            "contact_note": "synthetic-contact-999",
        },
    )
    assert created.status_code == 201
    report_id = created.json()["id"]

    # readonly detail & list omit both contact_note and owner_id completely
    ro_detail = api_client.get(f"/api/v1/reports/{report_id}", headers=_auth("tok-readonly-test"))
    assert ro_detail.status_code == 200
    assert "contact_note" not in ro_detail.text
    assert "synthetic-contact-999" not in ro_detail.text
    assert "owner_id" not in ro_detail.text
    assert "student_a" not in ro_detail.text
    assert "edit_code_hash" not in ro_detail.text

    ro_list = api_client.get(
        "/api/v1/reports?q=Redaction+Check+Bottle&type=found&status=open",
        headers=_auth("tok-readonly-test"),
    )
    assert ro_list.status_code == 200
    assert len(ro_list.json()) >= 1
    assert "contact_note" not in ro_list.text
    assert "synthetic-contact-999" not in ro_list.text
    assert "owner_id" not in ro_list.text
    assert "student_a" not in ro_list.text

    # student_a, student_b, and coordinator see both contact_note and owner_id
    for token in ("tok-student-a-test", "tok-student-b-test", "tok-coordinator-test"):
        detail = api_client.get(f"/api/v1/reports/{report_id}", headers=_auth(token))
        assert detail.status_code == 200
        assert detail.json()["contact_note"] == "synthetic-contact-999"
        assert detail.json()["owner_id"] == "student_a"


def test_t4_server_side_validation_and_not_found(api_client):
    bad_payload = {
        "report_type": "stolen",
        "title": "",
        "description": "x",
        "campus_location": "x",
        "item_date": "not-a-date",
    }
    res = api_client.post("/api/v1/reports", headers=_auth("tok-student-a-test"), json=bad_payload)
    assert res.status_code == 422

    # Whitespace-only title rejected -> 422
    whitespace_payload = {
        "report_type": "lost",
        "title": "   ",
        "description": "Valid description",
        "campus_location": "Hall A",
        "item_date": "2026-12-17",
    }
    assert (
        api_client.post("/api/v1/reports", headers=_auth("tok-student-a-test"), json=whitespace_payload).status_code
        == 422
    )

    # Invalid query filter values -> 422
    assert api_client.get("/api/v1/reports?type=stolen", headers=_auth("tok-readonly-test")).status_code == 422
    assert api_client.get("/api/v1/reports?status=deleted", headers=_auth("tok-readonly-test")).status_code == 422

    # Non-existent report -> 404
    assert api_client.get("/api/v1/reports/999999", headers=_auth("tok-readonly-test")).status_code == 404
    assert api_client.post("/api/v1/reports/999999/claim", headers=_auth("tok-coordinator-test")).status_code == 404


def test_api_rejects_future_item_date_and_accepts_today(api_client):
    from datetime import timedelta

    from app.validation import campus_today

    payload = {
        "report_type": "found",
        "title": "Synthetic future-date check",
        "description": "Synthetic",
        "campus_location": "Main Library",
    }
    future = dict(payload, item_date=(campus_today() + timedelta(days=1)).isoformat())
    response = api_client.post("/api/v1/reports", headers=_auth("tok-student-a-test"), json=future)
    assert response.status_code == 422
    assert response.json()["detail"] == "Date cannot be in the future."

    today = dict(payload, item_date=campus_today().isoformat())
    assert api_client.post("/api/v1/reports", headers=_auth("tok-student-a-test"), json=today).status_code == 201
