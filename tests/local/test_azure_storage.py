import base64
import re
from io import BytesIO
from types import SimpleNamespace
from unittest.mock import MagicMock
from urllib.parse import parse_qs, urlparse

import pytest
from azure.core.exceptions import ResourceNotFoundError
from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.storage import (
    AzureBlobStorage,
    PhotoNotFoundError,
    _cached_storage,
    build_storage,
    get_storage,
)

FAKE_ACCOUNT_KEY = base64.b64encode(b"0" * 32).decode("ascii")
FAKE_CONN_STR = (
    "DefaultEndpointsProtocol=https;"
    "AccountName=lostfoundtest;"
    f"AccountKey={FAKE_ACCOUNT_KEY};"
    "EndpointSuffix=core.windows.net"
)
VALID_JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00H\x00H\x00\x00\xff\xd9"


@pytest.fixture(autouse=True)
def clear_storage_cache():
    _cached_storage.cache_clear()
    yield
    _cached_storage.cache_clear()


def test_azure_storage_requires_connection_string_and_container():
    with pytest.raises(ValueError, match="AZURE_STORAGE_CONNECTION_STRING"):
        build_storage(
            Settings(
                storage_backend="azure_blob",
                azure_storage_connection_string="",
                azure_storage_container="lostfound-photos",
            )
        )

    with pytest.raises(ValueError, match="AZURE_STORAGE_CONTAINER"):
        build_storage(
            Settings(
                storage_backend="azure_blob",
                azure_storage_connection_string=FAKE_CONN_STR,
                azure_storage_container="",
            )
        )


def test_azure_storage_upload_download_and_not_found(monkeypatch):
    stored: dict[str, tuple[bytes, str]] = {}

    def make_blob_client(key: str):
        blob = MagicMock()
        blob.url = f"https://lostfoundtest.blob.core.windows.net/lostfound-photos/{key}"

        def fake_upload(data, overwrite=False, content_settings=None):
            assert overwrite is True
            stored[key] = (data, content_settings.content_type)

        def fake_download():
            if key not in stored:
                raise ResourceNotFoundError("BlobNotFound")
            data, ctype = stored[key]
            downloader = MagicMock()
            downloader.readall.return_value = data
            downloader.properties = SimpleNamespace(
                content_settings=SimpleNamespace(content_type=ctype)
            )
            return downloader

        blob.upload_blob.side_effect = fake_upload
        blob.download_blob.side_effect = fake_download
        return blob

    fake_container = MagicMock()
    fake_container.get_blob_client.side_effect = make_blob_client
    fake_service = MagicMock()
    fake_service.get_container_client.return_value = fake_container
    monkeypatch.setattr(
        "app.storage.BlobServiceClient.from_connection_string",
        MagicMock(return_value=fake_service),
    )

    storage = AzureBlobStorage(FAKE_CONN_STR, "lostfound-photos")
    storage.upload_photo("reports/1/photo", VALID_JPEG, "image/jpeg")

    data, content_type = storage.get_photo("reports/1/photo")
    assert data == VALID_JPEG
    assert content_type == "image/jpeg"

    with pytest.raises(PhotoNotFoundError):
        storage.get_photo("reports/999/photo")


def test_azure_storage_generates_read_only_https_sas_url():
    storage = AzureBlobStorage(FAKE_CONN_STR, "lostfound-photos")
    url = storage.generate_temp_url("reports/42/photo", expires_in=300)

    parsed = urlparse(url)
    query = parse_qs(parsed.query)

    assert parsed.scheme == "https"
    assert parsed.netloc == "lostfoundtest.blob.core.windows.net"
    assert parsed.path == "/lostfound-photos/reports/42/photo"
    assert query["sp"] == ["r"]
    assert query["spr"] == ["https"]
    assert query["sr"] == ["b"]
    assert "se" in query and "sig" in query


def test_azure_storage_client_is_cached():
    cfg = Settings(
        storage_backend="azure_blob",
        azure_storage_connection_string=FAKE_CONN_STR,
        azure_storage_container="lostfound-photos",
    )
    first = build_storage(cfg)
    second = build_storage(cfg)
    assert isinstance(first, AzureBlobStorage)
    assert first is second


def test_end_to_end_temp_url_with_azure_storage(monkeypatch):
    stored: dict[str, tuple[bytes, str]] = {}
    storage = AzureBlobStorage(FAKE_CONN_STR, "lostfound-photos")

    def fake_upload(key: str, data: bytes, content_type: str):
        stored[key] = (data, content_type)

    def fake_get(key: str):
        if key not in stored:
            raise PhotoNotFoundError(key)
        return stored[key]

    monkeypatch.setattr(storage, "upload_photo", fake_upload)
    monkeypatch.setattr(storage, "get_photo", fake_get)

    app = create_app()
    app.dependency_overrides[get_storage] = lambda: storage
    with TestClient(app) as client:
        res = client.post(
            "/submit",
            data={
                "report_type": "found",
                "title": "Azure SAS Test Item",
                "description": "Testing Azure Blob adapter end-to-end",
                "campus_location": "Science Building",
                "item_date": "2026-12-17",
            },
            files={"photo": ("item.jpg", BytesIO(VALID_JPEG), "image/jpeg")},
        )
        assert res.status_code == 201

        report_id = int(re.search(r"Report #(\d+) created!", res.text).group(1))
        edit_code = re.search(r'<span class="code-box">([A-Z0-9]{8})</span>', res.text).group(1)

        photo_res = client.get(f"/reports/{report_id}/photo")
        assert photo_res.status_code == 200
        assert photo_res.headers.get("cache-control") == "no-store"
        assert photo_res.content == VALID_JPEG

        sas_res = client.post(
            f"/reports/{report_id}/temp-url",
            data={"edit_code": edit_code, "expires_in": "300"},
        )
        assert sas_res.status_code == 200
        sas_url = sas_res.json()["url"]
        assert sas_url.startswith(
            f"https://lostfoundtest.blob.core.windows.net/lostfound-photos/reports/{report_id}/photo?"
        )
        assert "sp=r" in sas_url and "spr=https" in sas_url
    app.dependency_overrides.clear()
