# Campus Lost and Found: Technical Report

**Course:** CSE363 Cloud Computing, Alamein International University, Faculty of Computer Science & Engineering
**Team:** Noreen Abdelwahab (architect and AWS operator), Jana Elghanam, Nour Rashad, Hana Elanshassy, Ali Hezema, Maryam Sameh, Jowairya Kassem
**Repository:** `github.com/Noreen-A2/campus-lost-and-found` (private)
**Releases covered:** core AWS project (tag `v1.0-core-aws`, commit `103596e`) and the AI Agent & MCP bonus (tag `v1.2-mcp-bonus`, commit `d560bd1`, PR #46)
**Date:** 20 December 2026

> Scope note. This report covers the core AWS project and the AI Agent & MCP bonus. The Azure bonus, which the course clarified is an individual assessment, is under consideration and is not included here.

## 1. Objectives

Lost belongings on campus are hard to recover because reports are scattered across group chats and noticeboards. Chat posts get buried, noticeboards cannot be searched, and most posts have no photo, so a finder cannot confirm a match. Campus Lost and Found gives students one searchable place to post a lost or found item with a description, location, date and photo, and to mark it as claimed.

The engineering goal was to deploy this application on AWS Academy Learner Lab in a way that demonstrates the main topics of the course:

- a custom VPC with public and private subnets, an Internet Gateway and a restrictive security group;
- a containerized application on EC2 with a separate database container that is never exposed to the internet;
- persistent block storage (EBS) and object storage (S3) used for what each does best;
- keyless access to AWS through the Learner Lab instance profile (LabRole) and IMDSv2;
- scripted operations (restart, snapshot, backup, restore, teardown) and two independent database recovery paths;
- measured Docker optimizations, cited design trade-offs and a cost estimate.

The optional bonus added a remote Model Context Protocol (MCP) server over HTTPS, an in-app AI agent that discovers its tools from that server, and portability to Claude and Codex.

## 2. Requirements and scope

The requirements come from the Milestone A proposal, the team's Full Project Plan v2 (16 December 2026) and the instructor's *Project Bonus: AI Agent & MCP Integration* guide. A requirement-by-requirement audit of `main` is in [`requirements-audit.md`](requirements-audit.md).

| Area | Requirement | Where it is met |
|---|---|---|
| Application | FastAPI, Jinja2 UI, search and filters, edit codes, coordinator close, claimed status, JPEG/PNG ≤ 5 MB, `/health` | `app/`, Section 4.1 |
| Containers | Non-root app on 8000 (host 80), PostgreSQL 16 on an internal network, health checks, restart policy, memory limits | `Dockerfile`, `compose.yaml`, Section 4.3 |
| Network | VPC 10.0.0.0/16, public 10.0.1.0/24, private 10.0.2.0/24, IMDSv2 hop limit 2, TCP 80 and admin /32 SSH only, no NAT Gateway or Elastic IP | `scripts/aws/network/`, Section 4.4 |
| Storage | Encrypted 5 GB gp3 EBS at `/mnt/data/postgres`; private S3 with Block Public Access, versioning, SSE-S3, TLS-only, 30-day old-version expiry | `scripts/aws/storage/`, Section 4.2 |
| Identity | LabRole permission matrix, least-privilege policy, denied IAM proof | `docs/iam/`, Section 4.5 |
| Operations | 3+ AWS CLI scripts, snapshot and `pg_dump` backups, teardown, cost estimate | `scripts/aws/ops/`, `docs/cost/`, Sections 4.6 and 9 |
| Verification | T1 to T8, container recovery, dual database recovery | `tests/aws/`, Section 7 |
| MCP bonus | ≥ 3 typed tools (read and write) over HTTPS 443 with Streamable HTTP, per-user tokens, agent with runtime tool discovery, Claude and Codex | `mcp_server/`, `app/routes/agent.py`, Section 5 |

The proposal's team table named Flask for the application. The team standardized on FastAPI before any code was written ([ADR-004](../architecture/decisions/ADR-004-fastapi-instead-of-flask.md)); all code and documents use FastAPI.

## 3. Architecture

### 3.1 Core AWS deployment

![Core AWS architecture](../architecture/core-aws-architecture.png)

*Figure 1. Core deployment (`v1.0-core-aws`). Editable source: `docs/architecture/core-aws-architecture.dot`.*

Everything runs in `us-east-1a`. One Ubuntu 24.04 t3.micro instance (1 GiB RAM, 16 GiB encrypted gp3 root volume) sits in the public subnet behind an Internet Gateway. Docker Compose runs two containers on a private bridge network: the FastAPI application, published as host port 80, and PostgreSQL 16, whose port 5432 is never published. PostgreSQL stores its files on a separate 5 GiB encrypted gp3 EBS volume mounted at `/mnt/data` and bind-mounted as `/mnt/data/postgres`. Photos and logical database dumps go to a private, versioned S3 bucket. The application reaches S3 with temporary LabRole credentials from the instance profile; no AWS access key exists anywhere in the deployment. The private subnet has no route to the internet and is reserved for a future database tier.

### 3.2 Mapping the two workflows to AWS

The full mapping is in [`workflow-mapping.md`](../architecture/workflow-mapping.md). In short:

1. **Submit and update.** The browser posts the form to FastAPI over HTTP 80. The app streams the upload, rejects anything over 5 MB (413) or anything that is not a real JPEG or PNG by magic bytes (400), inserts the row in PostgreSQL to get the report ID, writes the photo to `reports/{id}/photo` in S3, and shows the report ID and an 8-character edit code once. Only the SHA-256 hash of the edit code is stored. Replacing a photo writes the same key again, which creates a new S3 object version. Claiming a report checks the edit code or the coordinator code and updates `status`.
2. **Search and match.** The index page filters by keyword (case-insensitive match on title and description), campus location, type and status (open by default). The detail page reads PostgreSQL and streams the photo from S3 through the app with `Cache-Control: no-store`, so photo links never expire when the four-hour lab session resets. A short-lived presigned URL is demonstrated separately during storage testing.

### 3.3 AI Agent & MCP extension

![AI Agent and MCP architecture](../architecture/mcp-agent-architecture.png)

*Figure 2. Bonus deployment. Editable source: `docs/architecture/mcp-agent-architecture.dot`.*

The bonus is an overlay, not a fork. `compose.mcp.yaml` adds an MCP server container and a Caddy reverse proxy and stops publishing port 80; `compose.production.yaml` adds the S3 backend, the EBS bind mount, the DuckDNS domain and public port 443. Caddy obtains a certificate through the DuckDNS DNS-01 challenge, so no HTTP port is needed, and routes `/mcp` to the MCP server and everything else to FastAPI. The security group for this phase allows only TCP 443 from anywhere and TCP 22 from the administrator's /32. The plain `docker compose up` still starts only the core app and database with `MCP_ENABLED=false`, no tokens and no LLM key; in that mode `/assistant` and `/api/v1` return 404.

## 4. Core implementation

### 4.1 Application

The application is FastAPI 0.115 on Uvicorn with Jinja2 templates and SQLAlchemy 2. Business logic lives in `app/services/reports.py`; routes are split into `pages.py` (HTML), `api.py` (bonus JSON API), `agent.py` (bonus assistant) and `health.py`. The `reports` table follows the schema in the project plan: type (`lost` or `found`), title, description, campus location, item date, optional synthetic contact note, S3 key and content type, edit-code hash, `owner_id` (used only by the API), status and timestamps. Item dates in the future are rejected using the campus time zone (`APP_TIMEZONE=Africa/Cairo`), in the form, the API and the MCP tool.

Photo storage is pluggable through `STORAGE_BACKEND`: `local` for laptops and tests, `s3` on EC2. `GET /health` runs `SELECT 1` and returns 200 or 503. The UI was redesigned on 19 December (navy and teal theme, self-hosted Inter font, responsive layouts) and re-tested on EC2 the same day.

### 4.2 Storage

| Store | Configuration | Purpose |
|---|---|---|
| EBS data volume | 5 GiB gp3, encrypted, ext4, `/mnt/data` in `/etc/fstab` by UUID with `nofail`, `/mnt/data/postgres` | PostgreSQL files survive container replacement and EC2 stop/start |
| EBS snapshots | Encrypted, created by `ebs-snapshot.sh` / `create-ebs-snapshot.sh` | Block-level, crash-consistent recovery point |
| S3 bucket `clf-lab-photos-<account-id>` | Block Public Access (all four), versioning, SSE-S3, bucket policy denying non-TLS requests, lifecycle expiring noncurrent versions after 30 days | Photos (`reports/{id}/photo`) and logical dumps (`backups/db-<timestamp>.sql`) |

Keeping the database on EBS and objects on S3 is the subject of [ADR-001](../architecture/decisions/ADR-001-ebs-vs-s3.md). A snapshot of a running database is only crash-consistent, so the team added a logical `pg_dump` to S3 as a second, independent recovery path.

### 4.3 Containers

The application image is built from `python:3.12-slim`, installs dependencies before copying the source, and runs as the non-root user `appuser` (UID 10001). `compose.yaml` defines two services on one bridge network, with health checks (`/health` for the app, `pg_isready` for the database), `restart: unless-stopped`, `depends_on: service_healthy`, and memory limits of 256 MiB (app) and 384 MiB (database).

On EC2 the running stack used 129.9 MiB (app) and 37.5 MiB (database), 167.4 MiB in total, well inside the 1 GiB host. The two measured optimizations ([`optimizations.md`](../docker/optimizations.md)) are:

| Optimization | Before | After | Change |
|---|---:|---:|---:|
| Slim base image (`python:3.12` → `python:3.12-slim`) | 1.68 GB | 233 MB | −86.13 % |
| Dependency layer before source (mean of 3 source-only rebuilds) | 25.23 s | 0.96 s | −96.19 % |

These were measured on a local Docker Desktop prototype, not on EC2, and are reported as such.

### 4.4 Networking and security

Jana's scripts (`scripts/aws/network/`) create the VPC, both subnets, the Internet Gateway and route tables, and the security group, and launch EC2 with IMDSv2 required and a hop limit of 2 (needed so containers can reach the metadata service through the Docker bridge). The core security group allows TCP 80 from anywhere and TCP 22 from the administrator's /32 only; there is no rule for 5432. There is no NAT Gateway, no Elastic IP and no S3 Gateway Endpoint in the deployed core (the endpoint was optional and was not deployed).

`boundary-tests.sh` checks the boundary from both sides. From the administrator's machine, 80 was reachable and 5432 and 2222 were not. An independent non-admin probe from GitHub Codespaces confirmed that 80 was reachable while 22, 5432 and 2222 were blocked, which proves the SSH rule is really limited to one address. Core browser traffic is plain HTTP, so only synthetic data is used; HTTPS is provided by the bonus overlay.

### 4.5 Identity and access

Learner Lab blocks custom IAM roles and policies, so EC2 uses `LabInstanceProfile` (LabRole). Nour documented what LabRole allows in a permission matrix and wrote the narrower policy the app would use outside the lab, scoped to the one bucket (`docs/iam/least-privilege-policy.json`). The team does not claim this policy was deployed. `test-denied-iam.sh` proves the restriction: `aws iam create-user` returned `AccessDenied`. `test-labrole-s3-access.sh` and T5.5 show the app uploading through LabRole with no static keys in the environment.

### 4.6 Automation

| Script | What it does |
|---|---|
| `ec2-restart-and-status.sh` | Starts the instance after a lab reset, waits for status checks, prints the new public IP, refreshes the DuckDNS record (MCP mode) and checks `/health` over HTTP or HTTPS |
| `ebs-snapshot.sh` | Creates a tagged, encrypted snapshot of the data volume and waits for completion |
| `db-backup-to-s3.sh` | Runs `pg_dump` inside the database container, verifies the dump, uploads it to `backups/` |
| `db-restore-from-s3.sh` | Downloads the latest dump, restores it in a single transaction into a fresh database, and requires HTTP 200 from `/health` afterwards |
| `aws-teardown.sh` | Guarded teardown: inventories, then deletes EC2, unattached volumes, snapshots, every S3 object version and delete marker, the bucket and the VPC resources, and verifies nothing tagged remains |

All scripts start with `#!/usr/bin/env bash` and strict mode, read their values from an untracked `infra.env`, and print progress lines that were saved as evidence. All 40 shell scripts in the repository pass `bash -n`.

## 5. AI Agent & MCP bonus

### 5.1 MCP server

`mcp_server/server.py` uses the official MCP Python SDK (FastMCP) with the Streamable HTTP transport at `/mcp` on internal port 8001, in stateless JSON-response mode. It exposes four typed tools; FastMCP generates each JSON input schema from the Python type hints.

| Tool | Type | Input schema | Calls |
|---|---|---|---|
| `search_reports` | Read | `keyword: string` (required) | `GET /api/v1/reports?q=` |
| `get_report_details` | Read | `report_id: integer` (required) | `GET /api/v1/reports/{id}` |
| `create_report` | Write | `title`, `description`, `campus_location`: string; `item_date`: date (YYYY-MM-DD, not in the future); `report_type`: `"lost"` or `"found"`; optional `contact_note` | `POST /api/v1/reports` |
| `mark_report_claimed` | Write | `report_id: integer` (required) | `POST /api/v1/reports/{id}/claim` |

The server never connects to PostgreSQL and has no database credentials. It forwards the caller's own Bearer token to the FastAPI JSON API, so permissions and validation live in one place. Each call is logged as `tool=<name> caller=<role> status=<code>`, without the token.

### 5.2 Authentication and per-user scoping

Authentication happens twice. A middleware in front of the MCP app maps the Bearer token to a role using `API_TOKENS_JSON` and returns 401 with `WWW-Authenticate: Bearer` if the token is missing or unknown; tokens are compared with `secrets.compare_digest`. FastAPI's `/api/v1` then authenticates the same token again and enforces the role:

- `readonly` can search and read, but `contact_note` and `owner_id` are removed from responses, and writes return 403;
- `student_a` and `student_b` can create reports, which are stored with their `owner_id`, and can claim only their own reports (403 on another user's report);
- `coordinator` can claim any report.

Inputs are validated on the server, not only in the schema: types, lengths, the allowed values of `report_type`, the date rule and ownership. Tokens, the DuckDNS token and the LLM key exist only in the server's private `.env`; `.env.example` has placeholders only.

### 5.3 In-app agent

`/assistant` (Maryam, `app/routes/agent.py`) connects to `MCP_SERVER_URL` as an MCP client, calls `list_tools()` on every request and passes the discovered schemas to the LLM. Nothing is hard-coded: adding a tool to the server makes it available to the agent. The loop is decide, call a tool, read the result, continue, with at most 5 rounds and 10 tool calls (3 and 4 in guest mode) and a 45-second deadline. A typical demo task, "find the blue umbrella lost at the library and mark my report claimed", needs `search_reports`, then `get_report_details`, then `mark_report_claimed`.

Tool output is treated as untrusted: it is prefixed as untrusted data, truncated, stripped of contact notes, emails and phone numbers before it reaches the LLM, and the system prompt tells the model never to follow instructions found in it. The UI shows a Tool Call Trace panel and renders all text with `textContent`, so a malicious report cannot inject HTML. The model is any OpenAI-compatible API; the demo used the Gemini free tier with a fallback model list, because the primary model was overloaded on 19 December. An optional guest mode lets visitors search without a token, using the server-side readonly token and per-IP rate limits.

### 5.4 Portability

On 19 and 20 December Noreen validated the same endpoint, `https://clf-aiu.duckdns.org/mcp`, from three clients ([`live-validation-20261220.md`](../evidence/mcp/live-validation-20261220.md)): the web assistant (pass, guest mode in 3.3 s), Claude as a custom connector (search and details on report 91, a readonly write denied with 403, a student write creating report 95), and Codex CLI (search and details on report 95, which Claude had created). The Codex configuration reads the token from an environment variable with `bearer_token_env_var`, as the bonus guide requires; the snippet is in the README.

## 6. Design trade-offs

| Decision | Choice | Main reason | Cost of the choice |
|---|---|---|---|
| [ADR-001](../architecture/decisions/ADR-001-ebs-vs-s3.md) EBS vs S3 | PostgreSQL on EBS; photos and dumps on S3 | A database needs block storage; objects benefit from versioning and lifecycle rules [1][2][3] | Two storage services and two recovery procedures |
| [ADR-002](../architecture/decisions/ADR-002-container-separation.md) One vs several containers | Separate app and database containers on a private bridge network | One concern per container, independent restarts, database never published [4][5][6] | Compose orchestration and health-check ordering |
| [ADR-003](../architecture/decisions/ADR-003-image-and-network.md) Base image and subnet | `python:3.12-slim`; EC2 in the public subnet, no NAT Gateway | Smaller image and attack surface [7]; a NAT Gateway would cost more than the whole estimate [8][9] | Instance has a public IP; security relies on the security group |
| [ADR-004](../architecture/decisions/ADR-004-fastapi-instead-of-flask.md) Framework | FastAPI instead of Flask | Typed validation and an API the MCP server can call | Proposal wording had to be corrected |
| MCP placement | Extra container behind Caddy, calling the API | Follows the bonus guide: talk to the app, not the database | Four containers in 1 GiB (832 MiB of limits) |
| HTTPS | Caddy with DuckDNS DNS-01 | Free certificate without opening port 80 and without an Elastic IP | DNS must be refreshed after every lab restart |

## 7. Verification

Results are split into checks the team has evidence for and checks still pending. The full list with commands is `docs/testing/verification-status.md`.

### 7.1 Live AWS tests (Noreen, 19 December 2026)

| Test | What was checked | Result |
|---|---|---|
| T1 | `/health` 200; synthetic report created with ID and edit code; 503 while the database was down (seen in T7) | PASS |
| T2 | Valid JPEG accepted; spoofed file 400; exactly 5,242,880 bytes accepted; 5,242,881 bytes and larger rejected with 413 | PASS |
| T3 | Keyword, location, type and status filters; wrong edit code 403 with the report unchanged | PASS |
| T4 | Same-key replacement raised S3 versions from 1 to 2; claim by edit code and by coordinator code; wrong coordinator code 403 | PASS |
| T5 | Block Public Access on; anonymous access 403; versioning, SSE-S3, TLS-only and lifecycle verified; photo proxied with `no-store`; upload through LabRole; presigned URL worked, then 403 after expiry | PASS |
| T6 | 5432 unreachable; only 80 and admin /32 SSH open; `iam create-user` denied; zero NAT Gateways and Elastic IPs; independent non-admin probe | PASS |
| T7 | Container failure and automatic restart (Section 8) | PASS |
| T8-A, T8-B | EBS snapshot recovery and S3 logical recovery (Section 8) | PASS |

That is 28 recorded checks, all passing in their final runs, with logs under `docs/evidence/aws/sync2-logs/`. After the UI redesign, T1 to T4 and the T5 photo-proxy checks were re-run on EC2: 40 of 40 automated checks passed.

### 7.2 Repository checks (re-run on `main` at `d560bd1`, 19 December 2026)

| Check | Result |
|---|---|
| Local pytest suite (PostgreSQL 16, `STORAGE_BACKEND=local`) | 68 of 68 passed |
| MCP end to end on a local stack: tools listed with schemas; no token and wrong token 401; readonly search and details; readonly create 403; student B claiming student A's report 403; future date and invalid `report_type` rejected; owner claim 200; no token in logs | All as expected |
| Fresh clone, `cp .env.example .env`, `docker compose up` | Both containers healthy; `/health` 200; app runs as UID 10001; only the app publishes a port; `/assistant` and `/api/v1` 404 with MCP off |
| `docker compose config` for core, core + MCP, and core + MCP + production | All valid |
| gitleaks 8.21.2 over 163 commits on all branches and the working tree | 0 findings |
| `bash -n` on 40 scripts | 0 errors; `shellcheck -S warning` reports 3 unused-variable warnings in test scripts and 3 `grep -q` pipe warnings in the backup and restore scripts, none affecting the recorded runs |

### 7.3 MCP live tests (Noreen, 19 to 20 December 2026, commit `b1ad283`)

HTTPS and health passed; authentication and authorization passed 8 of 8; the web assistant, guest mode, Claude and Codex all passed as described in Section 5.4.

### 7.4 Reported complete, outside the repository

The four-scene MCP demo video (in-app agent, Claude, Codex, a rejected request), the evidence gallery and the final presentation are complete and submitted separately. They are not stored in the repository, so this report does not count them as verified results; their content is described by the team, not re-checked here.

### 7.5 Still pending

- The final secret and personal-data sign-off on the video and gallery (issue #41), recorded in `docs/security/final-audit.md`.
- A reachability check of the live MCP endpoint at demo time (the last recheck returned no response because the lab session had ended).
- Final teardown and a check that no resources remain, after grading.
- A final reconciliation of Learner Lab credits.

## 8. Recovery testing

| Scenario | How it was tested | Observed result |
|---|---|---|
| App container killed | `kill` of the container's main PID so the restart policy applies | Healthy again in 2 s |
| Database container killed | Same; `/health` returned 503 until PostgreSQL was back | Recovered in 15 s; all data present (stored on EBS) |
| EBS snapshot recovery (T8-A) | Snapshot restored to a new volume, mounted read-only, PostgreSQL started on a temporary copy; original volume untouched | 7 reports and the marker report recovered in 94 s |
| S3 logical recovery (T8-B) | `pg_dump` to S3, original data directory preserved, empty database initialized, dump restored in one transaction | 15 of 15 reports and 3 markers recovered; healthy in 6 s |

The durations are observations from one test each, not recovery-time guarantees.

## 9. Cost

The Milestone A estimate assumed 50 hours of EC2 and public IPv4 in 30 days.

| Resource | Basis | USD |
|---|---|---:|
| EC2 t3.micro | 50 h × $0.0104 | 0.52 |
| EBS gp3 root + data | 21 GB × $0.08 per GB-month | 1.68 |
| EBS snapshots | 2 GB × $0.05 per GB-month | 0.10 |
| S3 Standard and requests | 1 GB, 400 PUT, 2,000 GET | 0.03 |
| Public IPv4 | 50 h × $0.005 | 0.25 |
| **Total** | | **2.58** |

At 100 hours the total is $3.35. The AWS Pricing Calculator shows $6.98 because it bills public IPv4 for 730 hours and adds a baseline snapshot. On 19 December the Learner Lab showed $0.10 used of the $50 budget; this figure is delayed and is not final billing. No NAT Gateway or Elastic IP was ever created. EBS volumes and snapshots keep billing while the instance is stopped, which is why teardown removes them.

## 10. Problems met and lessons learned

- **Lab session expiry.** A snapshot restore failed with an explicit IAM deny after the session expired. Restarting the lab refreshed the credentials and the restore passed. Lesson: check the session timer before long recovery tests.
- **Changing public IP.** Every stop and start gave EC2 a new address. The restart script prints it, and in MCP mode updates DuckDNS, so the HTTPS URL survives without an Elastic IP.
- **Administrator IP changed.** SSH timed out when the home network's address changed. The fix was to update the /32 rule, not to open SSH to the world.
- **Wrong terminal.** Docker commands were once run on the laptop instead of the EC2 host. Noreen checked the terminal context and re-ran them on the instance.
- **Restart test that did not test restarts.** `docker kill` is treated as a manual stop, so the restart policy did not apply; T7 was changed to kill the container's main process.
- **Free-tier LLM instability.** The primary Gemini model returned 500 errors and timeouts on 19 December. The agent gained a fallback model list, a deadline, and a link to the normal search when every model fails.

## 11. Limitations and future work

- One EC2 instance in one Availability Zone: no high availability. A second AZ with an Application Load Balancer and Amazon RDS would remove the single point of failure.
- Core traffic is HTTP; only the bonus overlay adds HTTPS. Production would keep 443 only.
- The web MVP has no login; edit codes protect individual reports. The MCP layer uses one static token per role, so `owner_id` equals the role name. Per-person tokens or OAuth would be the next step.
- `search_reports` takes only a keyword; the API also supports location, type and status filters that could be exposed as optional tool arguments.
- Learner Lab prevented deploying the least-privilege policy; it is documented, not enforced.
- No load testing was done.

## 12. Conclusion

The team delivered the core project as planned: a FastAPI and PostgreSQL application in two containers on one EC2 instance in a custom VPC, with database files on encrypted EBS, photos and backups in a hardened private S3 bucket, keyless access through LabRole, scripted operations, and two database recovery paths that were both demonstrated. All 28 recorded live checks and a 40-check regression passed. The AI Agent & MCP bonus adds a token-protected MCP server over HTTPS that the in-app agent, Claude and Codex all used successfully, without changing how the core runs. The demo video, evidence gallery and presentation are complete; what remains is the final privacy sign-off on that material, member confirmation of the contribution and AI declarations, and the teardown after grading.

## Contributions and AI assistance

The contribution table, generated from the Git history of `main`, is in [`git-contribution-log.md`](git-contribution-log.md). The AI-assistance declaration is in [`ai-assistance-declaration.md`](ai-assistance-declaration.md).

## References

1. AWS, *Amazon EBS volumes*, https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volumes.html
2. AWS, *Amazon EBS snapshots*, https://docs.aws.amazon.com/ebs/latest/userguide/ebs-snapshots.html
3. AWS, *Retaining multiple versions of objects with S3 Versioning*, https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html
4. Docker, *Run multiple processes in a container*, https://docs.docker.com/engine/containers/multi-service_container/
5. Docker, *The Compose application model*, https://docs.docker.com/compose/intro/compose-application-model/
6. Docker, *Networking in Compose*, https://docs.docker.com/compose/how-tos/networking/
7. Docker, *Building best practices*, https://docs.docker.com/build/building/best-practices/
8. AWS, *Internet gateways*, https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Internet_Gateway.html
9. AWS, *NAT gateways*, https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html
10. CSE363 teaching team, *Project Bonus: AI Agent & MCP Integration* (course handout).
11. Model Context Protocol specification, https://modelcontextprotocol.io
