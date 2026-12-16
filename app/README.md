# app/ — FastAPI application

**Owner:** Hana (agent files: Maryam) · **Branches:** `feat/application` (core), `feat/azure-bonus`, `feat/mcp-agent`

Planned files (created by the owner, not yet implemented):

| File | Purpose |
|------|---------|
| `main.py` | FastAPI app factory, routers, templates |
| `config.py` | Settings from environment variables only (`.env.example`) |
| `database.py` | SQLAlchemy engine/session for PostgreSQL 16 |
| `models.py` | `reports` table (see shared contract §5), including `owner_id` |
| `auth.py` | Bearer token → role mapping from `API_TOKENS_JSON` (MCP bonus) |
| `validation.py` | Streamed 5 MB limit (413) and JPEG/PNG magic bytes (400) |
| `storage.py` | `LocalStorage`, `S3Storage` (core), `AzureBlobStorage` (Azure bonus) |
| `services/reports.py` | All business logic (shared by web, API and agent) |
| `routes/pages.py` | Web pages |
| `routes/health.py` | `GET /health` (`SELECT 1`; 200 / 503) |
| `routes/api.py` | `/api/v1/*` scoped JSON API (MCP bonus) |
| `routes/agent.py` | `/assistant` AI agent, only when `MCP_ENABLED=true` (**Maryam**) |
| `templates/` | `base.html`, `index.html`, `submit.html`, `detail.html` (Hana); `assistant.html` (Maryam) |
| `static/` | CSS |

Rules: no credentials in code; boto3 default credential chain (LabRole); edit code shown once and stored as SHA-256; photos proxied with `Cache-Control: no-store`. Unit tests go in `tests/local/`.
