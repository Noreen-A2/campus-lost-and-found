# Campus Lost and Found

> CSE363 Cloud Computing project, Alamein International University (Faculty of Computer Science & Engineering).
> A containerized FastAPI web application on AWS that gives students one searchable place to report lost and found items, with an optional AI agent and remote MCP server.

## Submission status (20 December 2026)

Both release tags are published: `v1.0-core-aws` (commit `103596e`) and `v1.2-mcp-bonus` (commit `d560bd1`, PR #46).

| Part | Status | Where |
|------|--------|-------|
| **Core AWS project** | Deployed on AWS Academy Learner Lab and verified: 28/28 live checks (T1 to T8) and a 40/40 regression after the UI redesign. Tag `v1.0-core-aws`. | [Technical report](docs/reports/core-technical-report.md), [test results](tests/aws/test-result-tables.md) |
| **AI Agent & MCP bonus (10 marks)** | Merged to `main` (PR #46). Live-validated over HTTPS from the web assistant, Claude and Codex on 19 to 20 December. Tag `v1.2-mcp-bonus`. Four-scene demo video recorded. | [Section 6](#6-ai-agent--mcp-bonus), [live validation](docs/evidence/mcp/live-validation-20261220.md) |
| **Azure bonus** | Under consideration; not included in this submission. The course clarified that the Azure bonus is an individual assessment. | — |

The demo video, evidence gallery and final presentation are complete and are submitted separately from this repository. What is verified, what is reported complete, and what is still pending is listed in [docs/testing/verification-status.md](docs/testing/verification-status.md).

### Submission documents

| Document | Purpose |
|----------|---------|
| [Technical report](docs/reports/core-technical-report.md) ([PDF](docs/reports/Campus-Lost-and-Found-Technical-Report.pdf), [DOCX](docs/reports/Campus-Lost-and-Found-Technical-Report.docx)) | Architecture, implementation, verification, cost, trade-offs, lessons (core + MCP bonus); 10 A4 pages |
| [Verification status](docs/testing/verification-status.md) | Verified results versus pending checks, with evidence links |
| [Requirements audit](docs/reports/requirements-audit.md) | Each requirement from the proposal, plan v2 and the bonus guide, with its status and evidence |
| [Contribution log](docs/reports/git-contribution-log.md) | Per-member contributions generated from the Git history of `main` |
| [AI-assistance declaration](docs/reports/ai-assistance-declaration.md) | Which AI tools were used, for what, and how the output was checked |
| [Core architecture diagram](docs/architecture/core-aws-architecture.png) · [MCP architecture diagram](docs/architecture/mcp-agent-architecture.png) | Editable sources: the `.dot` files next to them |
| [Architecture decision records](docs/architecture/decisions/) | Cited trade-offs: EBS vs S3, container separation, base image and subnet, FastAPI |
| [AWS execution evidence](docs/evidence/aws/sync2-logs/) | Redacted logs from the live runs |

---

## 1. Problem and goal

Lost belongings are hard to recover on campus because reports are scattered across group chats and noticeboards. Chat posts get buried, noticeboards cannot be searched, and many posts have no photo, so a finder cannot verify a match. Campus Lost and Found gives students one searchable place to post lost or found items with a description, location and photo, and to mark an item as claimed.

| User | What they do |
|------|--------------|
| Student who lost an item | Posts a *lost* report |
| Student who found an item | Posts a *found* report and searches open lost reports |
| Lost-property coordinator (optional) | Closes resolved listings with the `COORDINATOR_CODE` |

Login is out of scope for the web MVP. Each report gets an 8-character edit code, stored only as a SHA-256 hash. All data, photos, screenshots and videos are synthetic.

**Workflows.** (1) *Submit and update:* the server streams the upload, rejects files over 5 MB (413) and anything that is not a real JPEG or PNG by magic bytes (400), stores the photo at `reports/{id}/photo` in a private S3 bucket and the metadata in PostgreSQL on EBS, and shows the report ID and edit code once. Replacing the photo creates a new S3 version of the same key; claiming checks the edit code or the coordinator code. (2) *Search and match:* filter by keyword, location, type and status (open by default); photos are streamed through the app with LabRole (`Cache-Control: no-store`), so links never expire when the lab session resets.

## 2. Architecture

### 2.1 Core AWS (`v1.0-core-aws`)

![Core AWS architecture](docs/architecture/core-aws-architecture.png)

- `us-east-1a`, VPC `10.0.0.0/16`, public subnet `10.0.1.0/24` (route to the Internet Gateway), private subnet `10.0.2.0/24` (no internet route, reserved).
- One EC2 t3.micro, Ubuntu 24.04, 16 GiB encrypted gp3 root, IMDSv2 required with hop limit 2, `LabInstanceProfile` (LabRole). No stored AWS keys.
- Security group: TCP 80 public, TCP 22 from the admin /32 only, nothing for 5432. No NAT Gateway, no Elastic IP.
- Docker Compose: FastAPI (non-root UID 10001, container 8000 → host 80, 256 MiB) and PostgreSQL 16 Alpine (5432 unpublished, 384 MiB) on a private bridge network.
- 5 GiB encrypted gp3 EBS at `/mnt/data`, bind-mounted as `/mnt/data/postgres`; encrypted snapshots.
- Private S3: Block Public Access, versioning, SSE-S3, TLS-only policy, 30-day noncurrent-version expiry. Prefixes `reports/` (photos) and `backups/` (`pg_dump`).

### 2.2 AI Agent & MCP bonus

![AI Agent and MCP architecture](docs/architecture/mcp-agent-architecture.png)

Caddy terminates HTTPS on 443 (certificate through the DuckDNS DNS-01 challenge, so port 80 stays closed) and routes `/mcp` to the MCP server and everything else to FastAPI. The MCP server calls only `http://app:8000/api/v1/*` and never the database. The security group for this phase allows TCP 443 and admin /32 SSH only. Authentication happens at the MCP server (token → role, else 401) and again at `/api/v1` (role checks, 403).

**Core independence.** Plain `docker compose up` starts only the app and database, with `MCP_ENABLED=false`, no tokens, no LLM key and no Azure credentials. In that mode `/assistant` and `/api/v1` return 404.

### 2.3 Design decisions

| Decision | Choice | Why |
|----------|--------|-----|
| Web framework | FastAPI + Jinja2 + SQLAlchemy | Typed validation and a JSON API for the MCP server ([ADR-004](docs/architecture/decisions/ADR-004-fastapi-instead-of-flask.md)) |
| Storage | PostgreSQL on EBS; photos and dumps on S3 | Block storage for the database, versioned objects for photos ([ADR-001](docs/architecture/decisions/ADR-001-ebs-vs-s3.md)) |
| Containers | Separate app and database containers | Independent restarts; database never published ([ADR-002](docs/architecture/decisions/ADR-002-container-separation.md)) |
| Image and subnet | `python:3.12-slim`; public subnet, no NAT Gateway | −86 % image size; NAT would exceed the budget ([ADR-003](docs/architecture/decisions/ADR-003-image-and-network.md)) |
| Backups | EBS snapshot **and** `pg_dump` to S3 | A snapshot of a running database is only crash-consistent |
| MCP exposure | Caddy on 443 with DuckDNS DNS-01 | Free certificate, no Elastic IP, port 80 closed |

## 3. Tech stack

| Layer | Technology |
|-------|-----------|
| Application | Python 3.12, FastAPI 0.115, Uvicorn, Jinja2, SQLAlchemy 2, psycopg 3, boto3 |
| Database | PostgreSQL 16 (`postgres:16-alpine`) |
| MCP bonus | MCP Python SDK (FastMCP, Streamable HTTP), OpenAI Python SDK against any OpenAI-compatible LLM API (Gemini free tier in the demo), Caddy 2 with `caddy-dns/duckdns` |
| Containers | Docker, Docker Compose (`compose.yaml`, `compose.mcp.yaml`, `compose.production.yaml`) |
| AWS | EC2, VPC, Internet Gateway, security groups, EBS gp3, S3, IAM (LabRole) |
| Automation | Bash, AWS CLI v2 |
| Tests | pytest (68 local tests), Bash T1 to T8 scripts against the live deployment |

## 4. Run locally (core only)

Requires Docker with Compose v2.

```bash
git clone https://github.com/Noreen-A2/campus-lost-and-found.git
cd campus-lost-and-found
cp .env.example .env            # .env is git-ignored; the defaults work locally
docker compose up -d --build    # app + db only
curl http://localhost/health    # {"status":"ok","db":"ok","storage":"local"}
```

Open <http://localhost>. Data is kept in `./local-data/postgres` (git-ignored). Stop with `docker compose down`.

Run the test suite against a local PostgreSQL 16 (database `lostfound`, user `lostfound_app`, password `change-me` on `localhost:5432`):

```bash
python -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q                       # 68 tests
```

## 5. Deploy on AWS (core)

Full runbooks: [network and compute](docs/deployment/network-and-compute.md), [EBS storage](docs/deployment/ebs-storage-runbook.md), [Docker deployment](docs/docker/deployment.md). Scripts read their settings from an untracked `infra.env` (`cp infra.env.example infra.env`).

1. **Network and compute** (`scripts/aws/network/`): `create-vpc.sh`, `create-subnets.sh`, `create-igw.sh`, `configure-routes.sh`, `create-security-groups.sh`, `create-ec2.sh`; then `boundary-tests.sh`.
2. **Storage and identity** (`scripts/aws/storage/`): `check-instance-profile.sh`, `create-ebs-volume.sh`, `mount-ebs-volume.sh` (on the instance), `create-s3-bucket.sh`, `test-s3-security.sh`, `test-s3-versioning.sh`, `test-presigned-url.sh`, `test-denied-iam.sh`.
3. **Application** (on EC2): clone the repo, `cp .env.example .env`, set `POSTGRES_DATA_PATH=/mnt/data/postgres`, `STORAGE_BACKEND=s3`, `S3_BUCKET_NAME=...` and a strong `POSTGRES_PASSWORD` and `COORDINATOR_CODE`, then `docker compose up -d --build`.
4. **Operations** (`scripts/aws/ops/`): `ec2-restart-and-status.sh` after each lab reset, `ebs-snapshot.sh`, `db-backup-to-s3.sh`, `db-restore-from-s3.sh`.
5. **Verification** (`tests/aws/`): T1 to T8 scripts; results in [test-result-tables.md](tests/aws/test-result-tables.md).
6. **Teardown** after grading: `scripts/aws/ops/aws-teardown.sh`.

**Cost.** Estimated $2.58 per 30 days at 50 active hours ($3.35 at 100 hours; the Pricing Calculator shows $6.98 because it bills public IPv4 for 730 hours). See [docs/cost/](docs/cost/).

## 6. AI Agent & MCP bonus

Everything in this section is optional and off by default.

### 6.1 Prerequisites

- The core stack deployed on EC2 with the EBS volume mounted at `/mnt/data`.
- A free DuckDNS subdomain and its token.
- The security group switched to TCP 443 + admin /32 SSH with `scripts/aws/network/update-sg-mcp-https.sh`.
- An API key for an OpenAI-compatible LLM (OpenAI, or Gemini through Google AI Studio).
- At least 1 GiB RAM; the four memory limits total 832 MiB. Building the Caddy image on the instance may need the optional 1 GB swap.

### 6.2 Environment variables (`.env`, never committed)

| Variable | Purpose |
|----------|---------|
| `MCP_ENABLED` | `true` enables `/assistant` and `/api/v1` (set automatically by `compose.mcp.yaml`) |
| `MCP_SERVER_URL`, `APP_INTERNAL_URL` | `http://mcp:8001/mcp` and `http://app:8000` (internal) |
| `API_TOKENS_JSON` | Map of Bearer tokens to roles `readonly`, `student_a`, `student_b`, `coordinator`; one token per role |
| `LLM_API_KEY`, `LLM_MODEL`, `LLM_BASE_URL`, `LLM_FALLBACK_MODELS` | In-app agent model. Gemini: `LLM_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai/` |
| `ASSISTANT_PUBLIC_READONLY_ENABLED` | Optional guest mode on `/assistant` (read tools only, rate limited) |
| `DOMAIN_NAME`, `DUCKDNS_TOKEN` | DuckDNS hostname (no scheme) and token for Caddy's DNS-01 challenge |

All variables, with defaults and comments, are in [.env.example](.env.example).

### 6.3 Create the tokens

```bash
python -c "import secrets; print(secrets.token_urlsafe(32))"    # run once per role
# .env (one line):
# API_TOKENS_JSON={"<readonly-token>":"readonly","<student-a-token>":"student_a","<student-b-token>":"student_b","<coordinator-token>":"coordinator"}
chmod 600 .env
```

Never commit tokens, paste them in issues, or show them in screenshots or videos. Rotate any token that leaks.

### 6.4 Run locally

```bash
docker compose -f compose.yaml -f compose.mcp.yaml up -d --build
# https://localhost (Caddy internal certificate) · MCP endpoint: https://localhost/mcp
```

### 6.5 Deploy on EC2

```bash
stack() { docker compose -f compose.yaml -f compose.mcp.yaml -f compose.production.yaml "$@"; }
mountpoint -q /mnt/data && test -d /mnt/data/postgres && stack config --quiet && stack up -d --build --wait
curl -fsS "https://$DOMAIN_NAME/health"      # 200
curl -i  "https://$DOMAIN_NAME/mcp"          # 401 without a token
```

After every lab restart, run `scripts/aws/ops/ec2-restart-and-status.sh` with `DEPLOY_MODE=mcp` to refresh the DuckDNS record and check HTTPS health. Details: [docs/docker/mcp-deployment.md](docs/docker/mcp-deployment.md).

**MCP URL:** `https://clf-aiu.duckdns.org/mcp` (Streamable HTTP, port 443). The endpoint is only online while the Learner Lab session is running.

### 6.6 Tools

| Tool | Read / write | Description | Input schema |
|------|--------------|-------------|--------------|
| `search_reports` | Read | Search lost and found reports by keyword | `keyword: string` (required) |
| `get_report_details` | Read | Retrieve details of a specific report | `report_id: integer` (required) |
| `create_report` | Write | Create a new lost or found report; `item_date` cannot be in the future | `title: string`, `description: string`, `campus_location: string`, `item_date: date (YYYY-MM-DD)`, `report_type: "lost" \| "found"` (all required); `contact_note: string` (optional) |
| `mark_report_claimed` | Write | Mark an authorized report as claimed | `report_id: integer` (required) |

| Role | Read | `create_report` | `mark_report_claimed` |
|------|------|-----------------|-----------------------|
| `readonly` | Yes, `contact_note` and `owner_id` hidden | 403 | 403 |
| `student_a`, `student_b` | Yes | Yes, owned by the caller | Own reports only, otherwise 403 |
| `coordinator` | Yes | Yes | Any report |

Missing or invalid token: 401. Each call is logged as `tool=<name> caller=<role> status=<code>`, never with the token.

### 6.7 In-app agent (`/assistant`)

The agent connects to the MCP server, lists the tools at runtime, and runs a tool-calling loop (up to 5 rounds and 10 tool calls, 45-second deadline). Example multi-step task with a student token: *"Find the blue umbrella lost at the library and mark my report as claimed"* → `search_reports` → `get_report_details` → `mark_report_claimed`. The Tool Call Trace panel shows every call. Tool output is treated as untrusted data: contact details are redacted before it reaches the LLM, and the model is told never to follow instructions inside it.

### 6.8 Claude custom connector

1. Make sure `https://<domain>/mcp` answers (401 without a token is expected).
2. In Claude, open the connector settings and add a custom connector.
3. Name: `Campus Lost and Found`. URL: `https://<domain>/mcp`, including `/mcp`.
4. In the authentication settings add the request header `Authorization` with the value `Bearer <token>` (a fixed credential, not OAuth). Use the `readonly` token for read-only demos.
5. Enable the connector in a chat and ask, for example, *"Search Campus Lost and Found for umbrella reports and show the details of the first one."*

Free Claude accounts allow one custom connector. To change the token, remove the connector and add it again.

### 6.9 Codex CLI

```bash
export CLF_MCP_TOKEN="<token>"     # in your shell only; never in the file
```

`~/.codex/config.toml`:

```toml
[mcp_servers.campus_lost_found]
url = "https://clf-aiu.duckdns.org/mcp"
bearer_token_env_var = "CLF_MCP_TOKEN"
```

Start Codex, run `/mcp` to confirm the server is connected and its four tools are listed, then ask Codex to use one, for example *"Use campus_lost_found to get the details of report 95."*

### 6.10 Troubleshooting

| Symptom | Likely cause and fix |
|---------|----------------------|
| 401 | Token missing, mistyped, or not in `API_TOKENS_JSON` on the server |
| 403 | The role cannot write (`readonly`) or the report belongs to another student |
| TLS or name error | Lab restarted and DuckDNS still points to the old IP: run `ec2-restart-and-status.sh` with `DEPLOY_MODE=mcp`; check `stack logs caddy` |
| Connection refused or timeout | Security group not switched to 443, or the stack is down (`stack ps`) |
| 502 from Caddy | `app` or `mcp` unhealthy: `stack ps`, `stack logs app mcp` |
| No tools listed | URL missing the `/mcp` path |
| `/assistant` returns 503 | `LLM_API_KEY` or `LLM_MODEL` empty, or every model in the fallback list failed (free-tier overload) |
| `/assistant` returns 429 | Free-tier quota or guest rate limit reached; wait and retry |

## 7. Repository layout

```
campus-lost-and-found/
├── app/                      # FastAPI app: main, config, database, models, auth, validation, storage
│   ├── services/reports.py   #   business logic
│   ├── routes/               #   pages.py, health.py, api.py (/api/v1), agent.py (/assistant)
│   ├── templates/ static/    #   Jinja2 UI
├── mcp_server/               # MCP server: server.py, auth.py, Dockerfile, requirements.txt
├── caddy/                    # Caddy image with the DuckDNS module, local and production Caddyfiles
├── scripts/aws/{network,storage,ops}/   # AWS CLI scripts
├── scripts/mcp/              # LLM provider smoke test
├── tests/local/              # pytest suite (68 tests)
├── tests/aws/                # T1–T8 live test scripts, plans and result tables
├── docs/
│   ├── architecture/         # diagrams (.png + .dot), workflow mapping, ADRs
│   ├── reports/              # technical report, contribution log, AI-assistance declaration
│   ├── testing/              # verification status, test plans
│   ├── evidence/             # redacted logs and screenshots from live runs
│   ├── deployment/ docker/ iam/ security/ cost/ mcp/ conventions/ integration/
├── Dockerfile, .dockerignore, compose.yaml          # core stack
├── compose.mcp.yaml, compose.production.yaml         # MCP bonus overlays
├── .env.example, infra.env.example                   # settings templates, no secrets
├── CONTRIBUTING.md
└── README.md
```

## 8. Team

All live AWS work ran in one AWS Academy Learner Lab account, operated by Noreen. Teammates built and tested their code and scripts locally and opened pull requests; Noreen reviewed, merged, ran them on AWS and committed redacted evidence. Contributions per member are in the [contribution log](docs/reports/git-contribution-log.md).

| Member | ID | Lead area | Main deliverables on `main` |
|--------|----|-----------|-----------------------------|
| Noreen Osama Youssry Abdelwahab | 23102386 | Solution Architect & Integrator, AWS operator | Architecture, ADRs, all live AWS runs and evidence, reviews and merges, MCP deployment and live validation, assistant hardening |
| Jana Mohamed Elghanam | 23101867 | Compute & Networking | VPC, subnet, IGW, route, security group and EC2 scripts; boundary tests; 443 security group script |
| Nour Ahmed Rashad | 23101495 | Identity & Storage | LabRole matrix, least-privilege policy, denied-IAM test, EBS and S3 scripts and runbook |
| Hana Sherif Abdelmoniem Mohamed Elanshassy | 23101499 | Application Development | FastAPI app, validation, edit codes, UI, storage layer, `/api/v1`, pytest suite |
| Ali Hassan Hezema | 23101422 | Docker & Deployment | Dockerfile, Compose, two measured optimizations, MCP server, Caddy HTTPS, MCP overlays |
| Maryam Mohamed Sameh | 23101479 | Automation & Cost | Restart, snapshot, backup, restore and teardown scripts; credit tracker; DuckDNS refresh; `/assistant` agent |
| Jowairya Mohamed Fahmy Mohamed Kassem | 23101379 | Testing & Documentation | T1–T8 scripts, test plans and result tables, report and README drafts, MCP test cases and storyboard |

## 9. Ground rules

- **FastAPI everywhere.** Non-root on container port 8000; PostgreSQL 16 on the internal network with 5432 unpublished.
- **Core independence.** `docker compose up` works with zero AI keys, zero Azure credentials and zero MCP containers.
- **Synthetic data only.** No real student data or photos in the app, screenshots or videos.
- **Zero secrets in Git.** Never commit `.env`, `infra.env`, cloud keys, LLM API keys, DuckDNS or Bearer tokens. Mask tokens in screenshots and videos.
- **Budget.** Everything fits 1 GiB RAM; zero Elastic IPs and zero NAT Gateways; full teardown after grading.

Development workflow, branches, tags and commit conventions: [CONTRIBUTING.md](CONTRIBUTING.md).
