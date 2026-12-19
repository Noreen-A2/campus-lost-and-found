# mcp_server/ — Remote MCP server (AI Agent & MCP bonus)

**Owner:** Ali (`server.py`, `Dockerfile`, `requirements.txt`); API contract from Hana's `/api/v1` · **Branch:** `feat/mcp-agent` · **Milestone:** M6

Files: `server.py`, `auth.py` (Bearer token check), `Dockerfile`, `requirements.txt`. Usage and tests: `docs/docker/mcp-guide.md`.

- Streamable HTTP transport at `/mcp`, internal port **8001**, behind Caddy on 443.
- Requires `Authorization: Bearer <token>`; forwards the caller's token to `http://app:8000/api/v1/*`.
- **Never** connects to PostgreSQL directly.
- Tools: `search_reports` (read), `get_report_details` (read), `create_report` (write), `mark_report_claimed` (write), each with a clear description and typed input schema.
- Logs `tool_name`, caller and status; never logs tokens.

The full MCP documentation (tool table with input schemas, token setup, Claude steps, Codex snippet, troubleshooting) is section 6 of the root [`README.md`](../README.md), based on Jowairya's draft in `docs/mcp/mcp-readme-section.md`.
