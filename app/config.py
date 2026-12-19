from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+psycopg://lostfound_app:change-me@localhost:5432/lostfound"
    storage_backend: str = "local"
    local_storage_dir: str = "/tmp/uploads"
    max_upload_mb: int = 5
    coordinator_code: str = ""

    aws_region: str = "us-east-1"
    s3_bucket_name: str = ""

    azure_storage_connection_string: str = ""
    azure_storage_container: str = "lostfound-photos"

    mcp_enabled: bool = False
    mcp_server_url: str = "http://mcp:8001/mcp"
    app_internal_url: str = "http://app:8000"
    api_tokens_json: str = "{}"

    llm_api_key: str = ""
    llm_model: str = ""
    # Empty = OpenAI's default endpoint. Any OpenAI-compatible endpoint works,
    # e.g. Gemini: https://generativelanguage.googleapis.com/v1beta/openai/
    llm_base_url: str = ""
    llm_timeout_seconds: float = 60.0
    # SDK retries on 429/5xx/timeouts with exponential backoff (honours Retry-After).
    llm_max_retries: int = 2
    # Strip contact fields, emails and phone numbers from tool output before
    # it is sent to the LLM provider. The UI trace still shows the raw result.
    llm_redact_personal_data: bool = True

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def max_upload_bytes(self) -> int:
        return self.max_upload_mb * 1024 * 1024


@lru_cache
def get_settings() -> Settings:
    return Settings()
