from abc import ABC, abstractmethod
from datetime import datetime, timedelta, timezone
from functools import lru_cache
from pathlib import Path
from typing import Tuple

import boto3
from azure.core.exceptions import ResourceNotFoundError
from azure.storage.blob import (
    BlobSasPermissions,
    BlobServiceClient,
    ContentSettings,
    generate_blob_sas,
)
from botocore.exceptions import ClientError

from app.config import Settings, get_settings


class PhotoNotFoundError(FileNotFoundError):
    """Raised when a photo key does not exist in storage."""


class StorageBackend(ABC):
    @abstractmethod
    def upload_photo(self, key: str, data: bytes, content_type: str) -> None:
        pass

    @abstractmethod
    def get_photo(self, key: str) -> Tuple[bytes, str]:
        pass

    @abstractmethod
    def generate_temp_url(self, key: str, expires_in: int = 300) -> str:
        pass


class LocalStorage(StorageBackend):
    def __init__(self, base_dir: str) -> None:
        self.base_dir = Path(base_dir).resolve()
        self.base_dir.mkdir(parents=True, exist_ok=True)

    def _resolve_path(self, key: str) -> Path:
        target = (self.base_dir / key).resolve()
        if self.base_dir not in target.parents:
            raise ValueError("Invalid storage key")
        return target

    def upload_photo(self, key: str, data: bytes, content_type: str) -> None:
        path = self._resolve_path(key)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        path.with_suffix(".meta").write_text(content_type, encoding="utf-8")

    def get_photo(self, key: str) -> Tuple[bytes, str]:
        path = self._resolve_path(key)
        if not path.is_file():
            raise PhotoNotFoundError(f"Photo not found: {key}")
        meta_path = path.with_suffix(".meta")
        content_type = (
            meta_path.read_text(encoding="utf-8").strip()
            if meta_path.is_file()
            else "application/octet-stream"
        )
        return path.read_bytes(), content_type

    def generate_temp_url(self, key: str, expires_in: int = 300) -> str:
        path = self._resolve_path(key)
        if not path.is_file():
            raise PhotoNotFoundError(f"Photo not found: {key}")
        return f"local://{key}?expires_in={expires_in}"


class S3Storage(StorageBackend):
    def __init__(self, bucket_name: str, region_name: str) -> None:
        if not bucket_name:
            raise ValueError("S3_BUCKET_NAME must be set when STORAGE_BACKEND=s3")
        self.bucket_name = bucket_name
        # No static credentials: uses boto3 default credential chain (EC2 LabRole)
        self.client = boto3.client("s3", region_name=region_name)

    def upload_photo(self, key: str, data: bytes, content_type: str) -> None:
        self.client.put_object(
            Bucket=self.bucket_name,
            Key=key,
            Body=data,
            ContentType=content_type,
        )

    def get_photo(self, key: str) -> Tuple[bytes, str]:
        try:
            response = self.client.get_object(Bucket=self.bucket_name, Key=key)
        except ClientError as exc:
            error_code = exc.response.get("Error", {}).get("Code", "")
            if error_code in {"NoSuchKey", "404"}:
                raise PhotoNotFoundError(f"S3 object not found: {key}") from exc
            raise
        body = response["Body"].read()
        content_type = response.get("ContentType", "application/octet-stream")
        return body, content_type

    def generate_temp_url(self, key: str, expires_in: int = 300) -> str:
        return self.client.generate_presigned_url(
            "get_object",
            Params={"Bucket": self.bucket_name, "Key": key},
            ExpiresIn=expires_in,
        )


class AzureBlobStorage(StorageBackend):
    def __init__(self, connection_string: str, container_name: str) -> None:
        if not connection_string:
            raise ValueError(
                "AZURE_STORAGE_CONNECTION_STRING must be set when STORAGE_BACKEND=azure_blob"
            )
        if not container_name:
            raise ValueError(
                "AZURE_STORAGE_CONTAINER must be set when STORAGE_BACKEND=azure_blob"
            )
        self.container_name = container_name
        self.service_client = BlobServiceClient.from_connection_string(connection_string)
        self.container_client = self.service_client.get_container_client(container_name)

    def upload_photo(self, key: str, data: bytes, content_type: str) -> None:
        blob_client = self.container_client.get_blob_client(key)
        blob_client.upload_blob(
            data,
            overwrite=True,
            content_settings=ContentSettings(content_type=content_type),
        )

    def get_photo(self, key: str) -> Tuple[bytes, str]:
        blob_client = self.container_client.get_blob_client(key)
        try:
            downloader = blob_client.download_blob()
            data = downloader.readall()
        except ResourceNotFoundError as exc:
            raise PhotoNotFoundError(f"Azure blob not found: {key}") from exc

        properties = getattr(downloader, "properties", None)
        content_settings = getattr(properties, "content_settings", None)
        content_type = (
            getattr(content_settings, "content_type", None)
            or "application/octet-stream"
        )
        return data, content_type

    def generate_temp_url(self, key: str, expires_in: int = 300) -> str:
        if expires_in <= 0:
            raise ValueError("expires_in must be positive")
        account_name = getattr(self.service_client, "account_name", None)
        credential = getattr(self.service_client, "credential", None)
        account_key = (
            credential.get("account_key")
            if isinstance(credential, dict)
            else getattr(credential, "account_key", None)
        )
        if not account_name or not account_key:
            raise ValueError(
                "AZURE_STORAGE_CONNECTION_STRING must include AccountName and AccountKey to sign SAS URLs"
            )

        blob_client = self.container_client.get_blob_client(key)
        expiry = datetime.now(timezone.utc) + timedelta(seconds=expires_in)
        sas_token = generate_blob_sas(
            account_name=account_name,
            container_name=self.container_name,
            blob_name=key,
            account_key=account_key,
            permission=BlobSasPermissions(read=True),
            expiry=expiry,
            protocol="https",
        )
        return f"{blob_client.url}?{sas_token.lstrip('?')}"


@lru_cache(maxsize=4)
def _cached_storage(
    backend: str,
    local_storage_dir: str,
    s3_bucket_name: str,
    aws_region: str,
    azure_storage_connection_string: str,
    azure_storage_container: str,
) -> StorageBackend:
    if backend == "local":
        return LocalStorage(local_storage_dir)
    if backend == "s3":
        return S3Storage(s3_bucket_name, aws_region)
    if backend == "azure_blob":
        return AzureBlobStorage(
            azure_storage_connection_string,
            azure_storage_container,
        )
    raise ValueError(f"Unsupported STORAGE_BACKEND: {backend}")


def build_storage(cfg: Settings) -> StorageBackend:
    return _cached_storage(
        cfg.storage_backend.strip().lower(),
        cfg.local_storage_dir,
        cfg.s3_bucket_name,
        cfg.aws_region,
        cfg.azure_storage_connection_string,
        cfg.azure_storage_container,
    )


def get_storage() -> StorageBackend:
    return build_storage(get_settings())
