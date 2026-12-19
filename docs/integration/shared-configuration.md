# Shared technical configuration and integration requirements

**Owner:** Noreen (Solution Architect & Integrator). Changes need Noreen's review because every area depends on this file.

This is the **contract** between areas, taken from the Full Project Plan (section 3). If your work needs a different value, open a PR that updates this file first.

---

## 1. Fixed platform values (AWS core)

| Item | Value | Used by |
|------|-------|---------|
| AWS account | One AWS Academy Learner Lab account, owned and operated by Noreen | All |
| Region / AZ | `us-east-1` / `us-east-1a` | All |
| VPC | `10.0.0.0/16` | Jana |
| Public subnet | `10.0.1.0/24`, route `0.0.0.0/0` → IGW, auto-assign public IPv4 | Jana |
| Private subnet | `10.0.2.0/24`, **no** IGW route | Jana |
| NAT Gateway / Elastic IP | **None** | Jana, Maryam |
| S3 Gateway Endpoint | Optional, only with instructor approval | Jana |
| EC2 | Ubuntu 24.04 LTS, `t3.micro` (1 GiB RAM), public subnet | Jana |
| Root volume | 16 GB gp3, encrypted | Jana |
| Metadata | IMDSv2 required, hop limit **2** (containers can reach LabRole) | Jana |
| Instance profile | `LabInstanceProfile` (role `LabRole`) | Nour |
| Data volume | 5 GB gp3, encrypted, us-east-1a, ext4, mounted at `/mnt/data` via `/etc/fstab` | Nour |
| Database directory | `/mnt/data/postgres` | Nour, Ali |
| S3 bucket | Private: Block Public Access, versioning, SSE-S3, TLS-only policy, 30-day noncurrent-version expiry | Nour |

## 2. Network and ports

| Flow | Port | Core | MCP phase |
|------|------|------|-----------|
| Internet → EC2 HTTP | 80 | Allowed | **Closed** (replaced by 443) |
| Internet → EC2 HTTPS | 443 | Closed | Allowed (Caddy) |
| Admin → EC2 SSH | 22 | Admin /32 only | Admin /32 only |
| Internet → PostgreSQL | 5432 | **Blocked** (no SG rule, not published) | Blocked |
| Internet → MCP server | 8001 | Not published | Not published (internal behind Caddy) |
| Host → app container | 80 → 8000 | Published | Not published (Caddy routes `/` → `app:8000`) |
| app → db | 5432 | Internal Docker network | Internal |
| mcp → app | 8000 | n/a | Internal: `http://app:8000/api/v1/*` |

## 3. Containers

| Service | Image | Port | User | Health check | Restart | Compose file |
|---------|-------|------|------|--------------|---------|--------------|
| `app` | `python:3.12-slim` | 8000 (host 80 in core) | non-root | `GET /health` | `unless-stopped` | `compose.yaml` |
| `db` | `postgres:16-alpine` | 5432 unpublished | postgres | `pg_isready` | `unless-stopped` | `compose.yaml` |
| `mcp` | `python:3.12-slim` | 8001 internal | non-root | TBD by Ali/Hana | `unless-stopped` | `compose.mcp.yaml` |
| `caddy` | Caddy with DuckDNS DNS plugin | 443 | — | — | `unless-stopped` | `compose.mcp.yaml` |

- App command: `uvicorn app.main:app --host 0.0.0.0 --port 8000`.
- `db` bind mount: `/mnt/data/postgres:/var/lib/postgresql/data`.
- Memory limits are required; the whole stack (including `mcp` and `caddy` in Phase 3) must fit **1 GiB RAM**. Optional 1 GB swap for builds on t3.micro (Ali documents it).
- **Core independence:** `docker compose up` (core file only) needs no AWS keys, Azure credentials, LLM keys or MCP containers. MCP is added with `docker compose -f compose.yaml -f compose.mcp.yaml up -d`.

## 4. Environment variables

### 4.1 Application (`.env`, from [`.env.example`](../../.env.example))

| Variable | Section | Purpose |
|----------|---------|---------|
| `DATABASE_URL` | Core | PostgreSQL 16 connection string to `db:5432` |
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | Core | DB initialisation |
| `STORAGE_BACKEND` | Core | `local`, `s3` or `azure_blob` |
| `LOCAL_STORAGE_DIR` | Core | Writable non-root path, e.g. `/tmp/uploads` |
| `MAX_UPLOAD_MB` | Core | `5` |
| `COORDINATOR_CODE` | Core | Optional passphrase to close resolved reports |
| `AWS_REGION` | Core | `us-east-1` |
| `S3_BUCKET_NAME` | Core | Private bucket (LabRole, no static keys) |
| `AZURE_STORAGE_CONNECTION_STRING` | Azure | Blank in the example; set only on the Azure VM |
| `AZURE_STORAGE_CONTAINER` | Azure | `lostfound-photos` |
| `MCP_ENABLED` | MCP | Default `false`; `true` enables `/assistant` |
| `MCP_SERVER_URL` | MCP | `http://mcp:8001/mcp` |
| `APP_INTERNAL_URL` | MCP | `http://app:8000` |
| `LLM_API_KEY`, `LLM_MODEL` | MCP | LLM provider for the in-app agent (server-side only) |
| `LLM_BASE_URL` | MCP | Empty = OpenAI. Gemini: `https://generativelanguage.googleapis.com/v1beta/openai/` with `LLM_MODEL=gemini-3.5-flash-lite`. HTTPS required (http only for localhost mocks) |
| `LLM_TIMEOUT_SECONDS`, `LLM_MAX_RETRIES` | MCP | Defaults `30` and `1`. Per AI request, capped by the deadline. Only 429 is retried, and only when `Retry-After` fits the deadline; timeouts are never retried |
| `LLM_FALLBACK_MODELS` | MCP | Optional comma list, e.g. `gemini-3.1-flash-lite`; tried in order if the previous model fails before any tool ran |
| `ASSISTANT_PUBLIC_READONLY_ENABLED`, `ASSISTANT_GUEST_TOOLS` | MCP | Default `false`; `true` enables tokenless read-only `/assistant/guest-chat` using the server's `readonly` token, rate limited per IP |
| `LLM_REASONING_EFFORT` | MCP | Empty: `low` for Gemini, not sent for OpenAI. `default` = never send |
| `ASSISTANT_DEADLINE_SECONDS` | MCP | Default `45`: whole `/assistant/chat` request; returns 504 with the completed steps |
| `APP_TIMEZONE` | Core + MCP | Default `Africa/Cairo`; report dates later than today here are rejected |
| `LLM_REDACT_PERSONAL_DATA` | MCP | Default `true`: contact notes, emails and phone numbers are removed from tool output sent to the LLM |
| `API_TOKENS_JSON` | MCP | Bearer token → role map (`readonly`, `student_a`, `student_b`, `coordinator`); assign **exactly one token per role** |

### 4.2 Scripts (`infra.env`, from [`infra.env.example`](../../infra.env.example))

Region, AZ, CIDRs, admin IP /32, instance/volume/bucket IDs, DuckDNS domain and token, Azure names. Every script loads this file; nothing is hard-coded.

## 5. PostgreSQL schema: `reports`

| Column | Type | Rules |
|--------|------|-------|
| `id` | `SERIAL` PK | Readable report ID shown to the user |
| `report_type` | `VARCHAR(10)` | Required: `lost` or `found` (enforced by `CHECK` constraint `ck_reports_report_type`) |
| `title` | `VARCHAR(120)` | Required |
| `description` | `TEXT` | Required |
| `campus_location` | `VARCHAR(100)` | Required |
| `item_date` | `DATE` | Required |
| `contact_note` | `VARCHAR(200)` | Optional, synthetic; redacted for the `readonly` token |
| `photo_s3_key` | `VARCHAR(255)` | `reports/{id}/photo` (same key on replace → new version) |
| `photo_content_type` | `VARCHAR(50)` | `image/jpeg` or `image/png` |
| `edit_code_hash` | `VARCHAR(64)` | SHA-256 of the 8-character edit code |
| `owner_id` | `VARCHAR(64)` | `NULL` for web posts; token's role/user ID for MCP posts (redacted for the `readonly` token) |
| `status` | `VARCHAR(16)` | `open` (server default) or `claimed` (enforced by `CHECK` constraint `ck_reports_status`) |
| `created_at`, `updated_at` | `TIMESTAMPTZ` | UTC; server default `now()`, `updated_at` refreshed by the app on update |

### 5.1 Database-level rules and changing the schema

- The rules above are enforced by PostgreSQL itself, not only by the app, so rows written with raw SQL, `psql` or a `pg_dump` restore follow the same rules. A row with another `report_type` or `status` value is rejected.
- `status`, `created_at` and `updated_at` have server defaults, so an `INSERT` that leaves them out still gets `open` and the current time.
- The app creates the table with SQLAlchemy `create_all` on startup. `create_all` only creates missing tables; it **never alters an existing table**. A `reports` table created before these rules were added keeps its old definition.
- **Dropping and recreating `reports` is acceptable only on an empty development database** (a local machine or a throwaway test container) that holds no data anyone needs. Never drop the table on the AWS EC2 or Azure database, or on any database that holds reports, evidence or backups you still need.
- To change the schema of a database that holds data, apply an `ALTER TABLE` by hand (e.g. `ALTER TABLE reports ADD CONSTRAINT ck_reports_status CHECK (status IN ('open', 'claimed'));`) after checking that existing rows satisfy it, take a `pg_dump` first, and get Noreen's review on the change to this section.

## 6. Application interfaces

### 6.1 Web (core)

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/` | Browse/search grid (`q` ILIKE, `location`, `type`, `status` default `open`) |
| GET/POST | `/submit` | Report form; shows report ID and edit code **once** |
| GET | `/reports/{id}` | Detail page |
| GET | `/reports/{id}/photo` | Photo proxied from storage, `Cache-Control: no-store` |
| POST | `/reports/{id}/photo` | Replace photo (edit code) |
| POST | `/reports/{id}/claim` | Mark claimed (edit code or `COORDINATOR_CODE`) |
| GET | `/health` | `SELECT 1` on PostgreSQL: 200 healthy, 503 unhealthy |

Upload rules: stream at most `MAX_UPLOAD_MB` (413 above), magic-byte check for JPEG/PNG (400 otherwise). Wrong edit code: 403.

### 6.2 Scoped JSON API (MCP bonus)

Mounted only when `MCP_ENABLED=true`. `Authorization: Bearer <token>` required. 401 for missing/invalid token, 403 for unauthorized writes or cross-user edits. Assign **exactly one token per role** in `API_TOKENS_JSON` — `owner_id` is stored as the role name, so issuing two tokens with the same role would share report ownership.

| Method | Path | Roles |
|--------|------|-------|
| GET | `/api/v1/reports` | all (`contact_note` and `owner_id` redacted for `readonly`) |
| GET | `/api/v1/reports/{id}` | all (`contact_note` and `owner_id` redacted for `readonly`) |
| POST | `/api/v1/reports` | `student_a`, `student_b`, `coordinator` (sets `owner_id`) |
| POST | `/api/v1/reports/{id}/claim` | owner or `coordinator` |

### 6.3 MCP server tools (`/mcp`, Streamable HTTP)

| Tool | Kind | Calls |
|------|------|-------|
| `search_reports` | read | `GET /api/v1/reports` |
| `get_report_details` | read | `GET /api/v1/reports/{id}` |
| `create_report` | write | `POST /api/v1/reports` |
| `mark_report_claimed` | write | `POST /api/v1/reports/{id}/claim` |

The MCP server forwards the caller's Bearer token, **never** connects to PostgreSQL, and logs `tool_name`, caller and status without tokens. The in-app agent discovers tools with `list_tools()` at runtime and treats tool output as untrusted.

## 7. Object storage layout

| Key | Content |
|-----|---------|
| `reports/{id}/photo` | Report photo (S3 versioning keeps history) |
| `backups/db-<timestamp>.sql` | `pg_dump` logical backup (S3 only) |

Azure Blob container `lostfound-photos` uses the same `reports/{id}/photo` keys.

## 8. Integration hand-offs

| From | To | Hand-off |
|------|----|----------|
| Jana | Noreen | `scripts/aws/network/*` + runbook; IDs printed for `infra.env` |
| Nour | Noreen | `scripts/aws/storage/*`, `docs/iam/*`; bucket name, mount verified |
| Hana | Ali, Maryam, Noreen | App entry point, `requirements.txt`, `/health`, env vars; later `/api/v1` (consumed by Ali's MCP server) |
| Ali | Maryam | MCP server tool list and URL for the `/assistant` agent |
| Ali | Noreen, Azure Operator | `Dockerfile`, `compose.yaml`, `compose.mcp.yaml`, `caddy/Caddyfile`, run commands |
| Maryam | Noreen, Azure Operator | `scripts/aws/ops/*`, `scripts/azure/ops/*`, cost tracker |
| Jowairya | Noreen | `tests/aws/*` to run inside AWS; runs public/remote tests herself |
| Noreen / Azure Operator | Everyone | Redacted logs and screenshots in `docs/evidence/` |
