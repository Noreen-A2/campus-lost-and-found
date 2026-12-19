# MCP README Section (DRAFT – issue #40)

> **Superseded.** The final, verified MCP documentation is section 6 of the root [`README.md`](../../README.md). This draft is kept as Jowairya's original #40 work.

**Branch:** `feat/mcp-agent` · **Status:** PENDING IMPLEMENTATION. Drop into README after #36/#38 are verified. Items marked **[PENDING]** are unverified.

## Campus Lost and Found – AI Agent & MCP (bonus)
The core app runs without any of this (`MCP_ENABLED=false`, no MCP containers).

### Prerequisites
Deployed core app; MCP containers via `compose.mcp.yaml`; DuckDNS domain; Caddy with the DuckDNS DNS module; SG allowing only 443 and admin /32 SSH; per-user tokens set by the operator.

### Environment variables
| Variable | Purpose | Example |
|---|---|---|
| `MCP_ENABLED` | Enables `/assistant` | `false` default |
| `MCP_SERVER_URL` | In-app agent's MCP URL | `http://mcp:8001/mcp` |
| `APP_INTERNAL_URL` | MCP→API base | `http://app:8000` |
| `LLM_API_KEY`, `LLM_MODEL` | In-app agent LLM | set locally, never committed |
| `LLM_BASE_URL` | OpenAI-compatible endpoint; empty = OpenAI | Gemini: `https://generativelanguage.googleapis.com/v1beta/openai/` + `LLM_MODEL=gemini-3.5-flash-lite` (optional `LLM_FALLBACK_MODELS=gemini-3.1-flash-lite`) |
| `API_TOKENS_JSON` | Tokens → roles `readonly`, `student_a`, `student_b`, `coordinator` | set on server only |

### Architecture
Client → HTTPS 443 (Caddy) → `/mcp` → MCP server (port 8001, internal) → `http://app:8000/api/v1/*` → app → PostgreSQL (unpublished). The MCP server never touches the DB and forwards the caller's Bearer token to the API, which enforces authorization. Transport: Streamable HTTP at `/mcp`.

### Tools
| Tool | Type | Maps to API (plan §4.4) | Input schema |
|---|---|---|---|
| `search_reports` | Read | `GET /api/v1/reports` | **[PENDING]** filters (keyword, type, location, status) – confirm names with Ali |
| `get_report_details` | Read | `GET /api/v1/reports/{id}` | `id` (integer) |
| `create_report` | Write | `POST /api/v1/reports` | type, title, description, campus_location, item_date, optional contact_note |
| `mark_report_claimed` | Write | `/api/v1/reports/{id}/claim` | `id` |

Roles: `readonly` sees `contact_note` redacted; cross-user writes return 403; missing/invalid token returns 401.

### Bearer token configuration
Tokens are created by the operator and stored only in the server environment. Never commit them; never paste them in screenshots. Placeholder: `<YOUR_TOKEN>`.

### Claude custom connector
1. Plugins → Add → custom connector. 2. Server URL: `https://<domain>/mcp`. 3. Continue (acknowledge unverified-connector notice). 4. **[PENDING]** Authentication: the dialog shows only a URL; how Claude supplies the Bearer token is **UNVERIFIED** (see `mcp-client-access-checklist.md`). 5. Ask Claude to run `search_reports`.

### Codex CLI
`codex mcp` offers `list/get/add/remove/login/logout`. Config in `~/.codex/config.toml` using `bearer_token_env_var` (plan §4.7). Template (token read from an env var, never written in the file):

```toml
[mcp_servers.campus_lost_found]
url = "https://<domain>/mcp"
bearer_token_env_var = "CLF_MCP_TOKEN"
```
Exact keys **[PENDING verification]** against the installed Codex version. Verify with `codex mcp list` and the in-session `/mcp` view.

### Troubleshooting
401 → missing/invalid token. 403 → role not allowed or other user's report. TLS error → DNS-01 certificate not issued or DuckDNS IP stale after lab restart (restart script refreshes IP). Connection refused → SG/Caddy. No tools listed → wrong path (must be `/mcp`). Tool returns odd text → treat as untrusted data.

### Security considerations
HTTPS 443 only; no custom ports; tokens scoped per user; server-side validation; logs record tool, caller, status only; tool output treated as untrusted (prompt-injection); no real PII.
