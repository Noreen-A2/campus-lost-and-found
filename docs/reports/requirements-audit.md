# Requirements Audit of `main`

**Audited:** `main` at `d560bd1` (PR #46 merged), 19 to 20 December 2026. Updated 20 December with the team's status. Tags were read from the remote and left unchanged: `v1.0-core-aws` → commit `103596e`, `v1.2-mcp-bonus` → commit `d560bd1`.
**Sources:** Milestone A proposal (MA); Full Project Plan v2, 16 December 2026 (P2, sections 1.2 and 6.1 to 6.3); instructor's *Project Bonus: AI Agent & MCP Integration* guide (BG, sections 1 to 9). The Azure bonus (P2 section 6.2) is under consideration and not audited here.
**Statuses:** **Met** (evidence exists) · **Met, note** (met with a caveat worth stating) · **Fixed by patch** (gap on `main`, closed by PR #63) · **Reported complete** (the team reports it done; it is outside the repository and was not re-checked) · **Pending** (work or a live step remains) · **Out of scope**.

## 1. Summary

The core project meets every requirement in P2 section 6.1, with live evidence for each. The MCP bonus meets the functional, security and portability requirements of BG section 9 with live evidence; three deliverables were missing on `main` (an MCP architecture diagram, a README with the tool table and client steps, and a filled contribution log), and the patch adds them. Both release tags are published. The team reports the four-scene demo video, the evidence gallery and the presentation as complete; they are outside the repository and are marked **Reported complete**, not Met. What remains is the privacy sign-off on that material (#41), a reachability check at demo time, and teardown after grading.

## 2. Core AWS project

| # | Requirement | Source | Status | Evidence on `main` |
|---|---|---|---|---|
| C1 | FastAPI app, non-root, container 8000 → host 80 | P2 1.2, 6.1 | Met | `Dockerfile` (UID 10001), `compose.yaml`; fresh-clone run: UID 10001, port 80 |
| C2 | Jinja2 UI with search and filters (keyword, location, type, status default open) | P2 4.4, MA | Met | `app/templates/`, `app/services/reports.py`; T3.1, T3.2 |
| C3 | 8-character edit code stored as SHA-256; close by edit code or `COORDINATOR_CODE`; claimed status | P2 4.4 | Met | `app/validation.py`, `app/services/reports.py`; T3.3, T4.2 to T4.4 |
| C4 | JPEG/PNG magic-byte check (400) and streamed 5 MB limit (413) | P2 4.4, MA | Met | `app/validation.py`, `app/routes/pages.py`; T2.2 to T2.5 (boundary at 5,242,880 bytes) |
| C5 | `GET /health` with `SELECT 1`, 200 or 503 | P2 4.4 | Met | `app/routes/health.py`; T1.1, T1.2 |
| C6 | PostgreSQL 16 on an internal network, 5432 unpublished | P2 1.2, 6.1 | Met | `compose.yaml`; T6.1; fresh-clone `docker compose ps` |
| C7 | Data at `/mnt/data/postgres` on an encrypted 5 GB gp3 EBS volume in us-east-1a | P2 6.1 | Met | `scripts/aws/storage/create-ebs-volume.sh`, `mount-ebs-volume.sh`; T7, T8-A |
| C8 | VPC 10.0.0.0/16, public 10.0.1.0/24, private 10.0.2.0/24 | P2 6.1 | Met | `scripts/aws/network/`; core diagram; report section 4.4 |
| C9 | IMDSv2 required, hop limit 2 | P2 6.1, MA | Met | `create-ec2.sh`; LabRole upload in T5.5 depends on it |
| C10 | SG: TCP 80 public + admin /32 SSH only; no NAT Gateway, no Elastic IP | P2 6.1 | Met | T6.2, T6.4; independent probe (#6) |
| C11 | Private S3: Block Public Access, versioning (same key verified), SSE-S3, TLS-only, 30-day old-version expiry | P2 6.1, MA | Met | `create-s3-bucket.sh`; T4.1, T5.1 to T5.3 |
| C12 | Photos proxied through the app via LabRole; presigned URL test | P2 6.1, MA | Met | `app/routes/pages.py` (`no-store`); T5.4 to T5.6 |
| C13 | LabRole permission matrix, least-privilege policy, denied IAM proof | P2 4.3, MA | Met, note | `docs/iam/`; T6.3. Policy documented, not deployable in Learner Lab (stated in report) |
| C14 | Boundary tests | P2 6.1 | Met | `boundary-tests.sh`; T6; Codespaces probe |
| C15 | T1 to T8, container recovery, dual DB recovery | P2 6.1 | Met | `tests/aws/`, `tests/aws/test-result-tables.md` (28/28); regression 40/40 |
| C16 | 3+ AWS CLI scripts | P2 6.1, MA | Met | `scripts/aws/ops/` (5 scripts) plus network and storage scripts |
| C17 | 2 measured Docker optimizations | P2 6.1, MA | Met, note | `docs/docker/optimizations.md`. Measured on a local prototype, not EC2 (stated) |
| C18 | 3 cited trade-offs | P2 4.1, MA | Met | ADR-001 to ADR-003, three AWS/Docker citations each |
| C19 | Pricing Calculator estimate and credit tracking | P2 4.6, MA | Met, note | `docs/cost/`; final reconciliation after teardown is pending |
| C20 | Git contribution log for all 7 members | P2 6.1 | **Fixed by patch** | `main` has only a template; the patch fills it from the Git history |
| C21 | FastAPI-consistent docs (Flask in MA corrected) | P2 1.2 | Met | ADR-004; "Flask" appears only where the correction is explained |
| C22 | Master README and core technical report | P2 4.7 | **Fixed by patch** | `main` README still says "Phase 0, no application code exists"; the report was a short draft. The patch rewrites both |
| C23 | Core independence: `docker compose up` with no AI keys, Azure credentials or MCP containers | P2 1.2, BG intro | Met | Fresh-clone run: healthy, 2 containers, `/assistant` and `/api/v1` 404 |
| C24 | Zero secrets in Git; only `.env.example` and `infra.env.example` | P2 1.2 | Met | gitleaks: 0 findings across 163 commits |
| C25 | Synthetic data only | P2 1.2 | Met (repository) / Pending sign-off (gallery, video) | No real emails, phones or IPs in tracked files; image and video review pending |
| C26 | Full AWS teardown after grading | P2 6.1 | Pending | `aws-teardown.sh` ready; run after grading (#43) |
| C27 | Tag `v1.0-core-aws` | P2 3.1 | Met | Annotated tag on commit `103596e`, unchanged |

## 3. AI Agent & MCP bonus

| # | Requirement | Source | Status | Evidence on `main` |
|---|---|---|---|---|
| M1 | MCP server with ≥ 3 tools on real data, at least one read and one create/update | BG 1, 9 | Met | 4 tools: `search_reports`, `get_report_details` (read); `create_report`, `mark_report_claimed` (write) |
| M2 | Clear names, descriptions and typed input schemas | BG 2, 9 | Met, note | FastMCP schemas from type hints (`Literal["lost","found"]`, `date`, `int`). Descriptions are short; `search_reports` takes only `keyword` |
| M3 | Remote, HTTPS on 443, Streamable HTTP at one `/mcp` endpoint, valid certificate, public domain | BG 3, 9 | Met | `compose.production.yaml`, `caddy/Caddyfile.production` (DuckDNS DNS-01); live at `https://clf-aiu.duckdns.org/mcp` |
| M4 | MCP server calls the app's API, not the database | BG 2, P2 6.3 | Met | `mcp_server/server.py` uses `APP_INTERNAL_URL/api/v1`; no DB driver in `mcp_server/requirements.txt`; MCP container on `mcp_network` only |
| M5 | Only 443 + admin SSH exposed; DB and MCP ports internal | BG 2, P2 6.3 | Met | `update-sg-mcp-https.sh` asserts exactly {443, 22/admin}; `compose.mcp.yaml` uses `expose` only |
| M6 | Token on every request; 401 for missing or invalid token | BG 4, 9 | Met | `mcp_server/auth.py`; live 8/8; local 401/401 |
| M7 | Tokens mapped to users/roles; one user cannot read or change another's data | BG 4 | Met, note | `app/auth.py`, `app/routes/api.py`; local cross-user claim 403. One token per role, so `owner_id` equals the role name (documented) |
| M8 | Least privilege; read-only token for demos | BG 4 | Met | `readonly` role: 403 on writes, contact and owner fields hidden |
| M9 | Server-side validation (types, lengths, allowed values, ownership) | BG 4, 9 | Met | Pydantic validation in `/api/v1`; future date and invalid type rejected |
| M10 | Secrets in environment variables; `.env.example` committed | BG 4, 9 | Met | `.env.example` placeholders; gitleaks clean |
| M11 | Tool results treated as untrusted | BG 4 | Met | `app/routes/agent.py`: untrusted prefix, truncation, PII redaction, system prompt rule, `textContent` rendering |
| M12 | Tool calls logged (tool, caller, status) without secrets | BG 4 | Met | `tool=… caller=<role> status=…`; no token in logs (local run) |
| M13 | Agent discovers tools from MCP at run time (no hard-coded list) | BG 5.1, 9 | Met | `session.list_tools()` on every request |
| M14 | Tool-calling loop completing a task with ≥ 2 chained calls | BG 5.1, 9 | Met | Loop up to 5 rounds / 10 calls; live web assistant PASS |
| M15 | Same server works from Claude (custom connector) | BG 5.2, 9 | Met | Live: report 91 read, report 95 created, readonly write 403 |
| M16 | Same server works from Codex | BG 5.3, 9 | Met | Live: report 95 read |
| M17 | Codex snippet with `bearer_token_env_var` in README | BG 5.3 | **Fixed by patch** | README section 6.9 |
| M18 | README: prerequisites, env vars, run locally, deploy, MCP URL, tool list with schemas, token setup, Claude steps, Codex snippet, troubleshooting | BG 6, 9 | **Fixed by patch** | README section 6 |
| M19 | Architecture diagram: app, agent, MCP server, EC2, SG, reverse proxy, three clients, where authentication happens | BG 6, 9 | **Fixed by patch** | `docs/architecture/mcp-agent-architecture.png` and `.dot` |
| M20 | Demo video: agent multi-step task, Claude, Codex, one 401; tool calls visible; tokens hidden | BG 6, 9 | Reported complete | Recorded per the team; not in the repository, so tool-call visibility and hidden tokens were not re-checked here. Storyboard: `docs/mcp/four-scene-video-storyboard.md` |
| M21 | Tag `v1.2-mcp-bonus` | P2 3.1 | Met | Annotated tag on commit `d560bd1` (verified on the remote) |
| M22 | MCP security audit and final audit | P2 4.3 | Met, note | Live results recorded; PR #63 updates the stale interim audit; video and gallery sign-off pending (#41) |

## 4. Other findings

| Finding | Impact | Recommendation |
|---|---|---|
| `requirements.txt` for the core image includes `openai` and `mcp` | Core image carries bonus libraries; runtime independence is not affected | Optional: move them to a bonus requirements file after grading |
| SC2337 in `db-backup-to-s3.sh` and `db-restore-from-s3.sh` (`... \| grep -q` under `pipefail`) | Could rarely report "service not found" falsely; the recorded runs were not affected | Optional one-line fix: `grep -Fxq db < <(docker compose config --services)`. Left out of the patch so the scripts stay identical to what was executed |
| Student IDs in the author lines of Ali's `docs/docker/*.md` | Final-audit expectation was IDs only in the README roster | Optional: remove or accept |
| Issue #35 assigned to Nour, labelled `owner:hana` | Credit confusion in the issue tracker | Reassign to Hana before closing |
| `tests/aws/test-result-tables.md` reviewer field still "PENDING REVIEW" | Cosmetic | Noreen signs it off |
