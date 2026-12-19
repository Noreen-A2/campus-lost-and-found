from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+psycopg://lostfound_app:change-me@localhost:5432/lostfound"
    storage_backend: str = "local"
    local_storage_dir: str = "/tmp/uploads"
    max_upload_mb: int = 5
    coordinator_code: str = ""
    # Campus time zone: report dates later than "today" here are rejected.
    app_timezone: str = "Africa/Cairo"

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
    # Per LLM request; always capped by the remaining assistant deadline.
    llm_timeout_seconds: float = 30.0
    # Only 429 rate limits are retried (honouring Retry-After), and only when
    # the wait fits inside the deadline. Timeouts are never retried.
    llm_max_retries: int = 1
    # Empty = "low" for Gemini (fastest level gemini-3.8-flash accepts), and
    # not sent for OpenAI. "default" = never send. Or: none|minimal|low|medium|high|xhigh.
    llm_reasoning_effort: str = ""
    # Whole /assistant/chat request (all LLM rounds + MCP calls). Keep it below
    # any proxy timeout; the UI waits a little longer than this.
    assistant_deadline_seconds: float = 45.0
    # Strip contact fields, emails and phone numbers from tool output before
    # it is sent to the LLM provider. The UI trace still shows the raw result.
    llm_redact_personal_data: bool = True
    # Optional comma-separated models on the same provider, tried in order when
    # the previous one fails (5xx/overload, timeout, 429) before any tool ran.
    llm_fallback_models: str = ""

    # Optional anonymous read-only web mode: POST /assistant/guest-chat uses the
    # server-side "readonly" token from API_TOKENS_JSON (never sent to clients).
    assistant_public_readonly_enabled: bool = False
    # Tools offered to guests (still enforced by /api/v1 role checks).
    assistant_guest_tools: str = "search_reports,get_report_details"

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
