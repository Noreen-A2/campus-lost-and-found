import re
from io import BytesIO

import pytest
from fastapi.testclient import TestClient

from app.config import get_settings
from app.main import create_app
from app.storage import LocalStorage, get_storage

VALID_JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00H\x00H\x00\x00\xff\xd9"
VALID_PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 16


@pytest.fixture
def client(tmp_path):
    app = create_app()
    storage = LocalStorage(str(tmp_path))
    app.dependency_overrides[get_storage] = lambda: storage
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


def _parse_submit_response(html: str) -> tuple[int, str]:
    id_match = re.search(r"Report #(\d+) created!", html)
    code_match = re.search(r'<span class="code-box">([A-Z0-9]{8})</span>', html)
    assert id_match is not None, "Expected report ID in confirmation HTML"
    assert code_match is not None, "Expected 8-char edit code in confirmation HTML"
    return int(id_match.group(1)), code_match.group(1)


def test_submit_with_photo_browse_replace_temp_url_and_claim(client):
    assert client.get("/submit").status_code == 200

    res = client.post(
        "/submit",
        data={
            "report_type": "found",
            "title": "Pytest Silver Keys",
            "description": "Found near Main Library entrance",
            "campus_location": "Main Library",
            "item_date": "2026-12-16",
            "contact_note": "Desk A",
        },
        files={"photo": ("keys.jpg", BytesIO(VALID_JPEG), "image/jpeg")},
    )
    assert res.status_code == 201
    report_id, edit_code = _parse_submit_response(res.text)

    # Search filtering uses contract params: q, location, type, status
    filtered = client.get("/?q=Pytest+Silver&location=Library&type=found&status=open")
    assert filtered.status_code == 200
    assert "Pytest Silver Keys" in filtered.text

    # Detail page renders
    detail = client.get(f"/reports/{report_id}")
    assert detail.status_code == 200
    assert "Pytest Silver Keys" in detail.text

    # Photo was actually stored and served with Cache-Control: no-store
    photo_res = client.get(f"/reports/{report_id}/photo")
    assert photo_res.status_code == 200
    assert photo_res.headers.get("cache-control") == "no-store"
    assert photo_res.headers.get("content-type") == "image/jpeg"
    assert photo_res.content == VALID_JPEG

    # Replace photo: wrong code -> 403, non-ASCII -> 403, bad image -> 400, oversized -> 413, valid -> 200
    assert (
        client.post(
            f"/reports/{report_id}/photo",
            data={"edit_code": "WRONG123"},
            files={"photo": ("new.png", BytesIO(VALID_PNG), "image/png")},
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"/reports/{report_id}/photo",
            data={"edit_code": "كود-خطأ"},
            files={"photo": ("new.png", BytesIO(VALID_PNG), "image/png")},
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"/reports/{report_id}/photo",
            data={"edit_code": edit_code},
            files={"photo": ("bad.png", BytesIO(b"not a png"), "image/png")},
        ).status_code
        == 400
    )
    assert (
        client.post(
            f"/reports/{report_id}/photo",
            data={"edit_code": edit_code},
            files={"photo": ("big.png", BytesIO(VALID_PNG + b"\x00" * (5 * 1024 * 1024)), "image/png")},
        ).status_code
        == 413
    )

    good_replace = client.post(
        f"/reports/{report_id}/photo",
        data={"edit_code": edit_code},
        files={"photo": ("new.png", BytesIO(VALID_PNG), "image/png")},
    )
    assert good_replace.status_code == 200
    assert good_replace.json()["photo_s3_key"] == f"reports/{report_id}/photo"

    updated_photo = client.get(f"/reports/{report_id}/photo")
    assert updated_photo.status_code == 200
    assert updated_photo.headers.get("content-type") == "image/png"
    assert updated_photo.content == VALID_PNG

    # temp-url uses POST (not GET query params) and enforces authorization
    assert client.get(f"/reports/{report_id}/temp-url?code={edit_code}").status_code == 405
    assert client.post(f"/reports/{report_id}/temp-url", data={"edit_code": "WRONG123"}).status_code == 403
    assert client.post(f"/reports/{report_id}/temp-url", data={"edit_code": "كود-خطأ"}).status_code == 403
    temp_url = client.post(f"/reports/{report_id}/temp-url", data={"edit_code": edit_code})
    assert temp_url.status_code == 200
    assert f"reports/{report_id}/photo" in temp_url.json()["url"]

    # Claim: wrong code -> 403, non-ASCII -> 403 (never 500), valid code -> 200
    assert client.post(f"/reports/{report_id}/claim", data={"edit_code": "WRONG123"}).status_code == 403
    assert client.post(f"/reports/{report_id}/claim", data={"edit_code": "كود-خطأ"}).status_code == 403
    claimed = client.post(f"/reports/{report_id}/claim", data={"edit_code": edit_code})
    assert claimed.status_code == 200
    assert claimed.json()["status"] == "claimed"

    assert "Pytest Silver Keys" in client.get("/?q=Pytest+Silver&status=claimed").text


def test_submit_without_photo_and_coordinator_claim(client, monkeypatch):
    res = client.post(
        "/submit",
        data={
            "report_type": "lost",
            "title": "Blue Spiral Notebook",
            "description": "Left in Hall C",
            "campus_location": "Hall C",
            "item_date": "2026-12-16",
        },
        files={"photo": ("", BytesIO(b""), "application/octet-stream")},
    )
    assert res.status_code == 201
    report_id, _ = _parse_submit_response(res.text)
    assert client.get(f"/reports/{report_id}/photo").status_code == 404

    with monkeypatch.context() as m:
        m.setenv("COORDINATOR_CODE", "coord-secret-test")
        get_settings.cache_clear()
        # Non-ASCII still returns 403 even when COORDINATOR_CODE is set
        assert (
            client.post(f"/reports/{report_id}/claim", data={"edit_code": "كود-عربي"}).status_code
            == 403
        )
        html_claim = client.post(
            f"/reports/{report_id}/claim",
            data={"edit_code": "coord-secret-test"},
            headers={"Accept": "text/html"},
        )
        assert html_claim.status_code == 200
        assert "Report marked as claimed." in html_claim.text
    get_settings.cache_clear()


def test_submit_rejects_invalid_and_oversized_uploads(client):
    fake = client.post(
        "/submit",
        data={
            "report_type": "lost",
            "title": "Fake File",
            "description": "Not an image",
            "campus_location": "Lab 1",
            "item_date": "2026-12-16",
        },
        files={"photo": ("fake.jpg", BytesIO(b"plain text pretending to be jpg"), "image/jpeg")},
    )
    assert fake.status_code == 400

    oversized = BytesIO(VALID_JPEG + b"\x00" * (5 * 1024 * 1024 + 10))
    too_big = client.post(
        "/submit",
        data={
            "report_type": "lost",
            "title": "Huge File",
            "description": "Over 5 MB limit",
            "campus_location": "Lab 1",
            "item_date": "2026-12-16",
        },
        files={"photo": ("huge.jpg", oversized, "image/jpeg")},
    )
    assert too_big.status_code == 413

    bad_type = client.post(
        "/submit",
        data={
            "report_type": "stolen",
            "title": "Invalid Type",
            "description": "Should fail report_type check",
            "campus_location": "Lab 1",
            "item_date": "2026-12-16",
        },
    )
    assert bad_type.status_code == 400


def test_storage_client_reused_and_static_css_served(client):
    assert get_storage() is get_storage()
    css = client.get("/static/styles.css")
    assert css.status_code == 200
    assert "--primary" in css.text
