# Campus Lost and Found

> CSE363 Cloud Computing project, Alamein International University (Faculty of Computer Science & Engineering).
> A containerized FastAPI web application on AWS that gives students one searchable place to report lost and found items.
> Scope: **Core AWS project** + **Azure bonus (5 marks)** + **AI Agent & MCP bonus (10 marks)**.

**Status:** Phase 0, project setup and coordination. No application code exists and no cloud resources are provisioned yet.

---

## 1. Problem and goal

Lost belongings are hard to recover on campus because reports are scattered across group chats and noticeboards. Chat posts get buried, noticeboards cannot be searched, and many posts have no photo, so a finder cannot verify a match.

Campus Lost and Found gives students one searchable place to post lost or found items with a description, location and photo, and to mark an item as claimed.

### Users

| User | What they do |
|------|--------------|
| Student who lost an item | Posts a *lost* report |
| Student who found an item | Posts a *found* report and searches open lost reports |
| Lost-property coordinator (optional) | Closes resolved listings with the `COORDINATOR_CODE` |

Login is **out of scope** for the web MVP. Each report gets an **8-character edit code** (stored only as a SHA-256 hash). The team uses **synthetic test data and photos only**.

### Key workflows

1. **Submit and update a report.** A student posts a lost or found item (title, description, campus location, date, optional synthetic contact note) and uploads a photo. The server streams the upload up to 5 MB (HTTP 413 above that), checks magic bytes for genuine JPEG/PNG (HTTP 400 otherwise), stores it at `reports/{id}/photo` in the private S3 bucket, and saves metadata in PostgreSQL on the EBS volume. The student sees the report ID and edit code once, and can later replace the photo (a new S3 version of the same key) or mark the report as claimed.
2. **Search and match.** A student filters reports by keyword, campus location, type (lost/found) and status (default: open), and opens a listing. The app reads PostgreSQL and streams the photo from S3 through LabRole (`Cache-Control: no-store`). This avoids presigned URLs expiring when the 4-hour Learner Lab session resets. A short-lived presigned URL is still demonstrated during storage testing.

---


## Core AWS implementation status — 2026-12-19

The core application has been deployed and tested on AWS Academy
Learner Lab by Noreen.

- All T1-T8 core test scripts passed.
- Both EBS snapshot and S3 logical database recovery were verified.
- The updated UI passed 40/40 automated regression checks.
- The FastAPI and PostgreSQL containers are healthy.
- Final documentation, evidence review and release approval are pending.
- Independent non-admin SSH probe verified successfully using GitHub Codespaces.

### Implementation documentation

- [Core technical report](docs/reports/core-technical-report.md)
- [Architecture diagram](docs/architecture/core-aws-architecture.png)
- [Editable architecture source](docs/architecture/core-aws-architecture.dot)
- [Workflow mapping](docs/architecture/workflow-mapping.md)
- [Architecture decision records](docs/architecture/decisions/)
- [Test results](tests/aws/test-result-tables.md)
- [AWS execution evidence](docs/evidence/aws/sync2-logs/)
- [AWS credit tracker](docs/cost/credit-tracker.md)

### Bonus clarification

The Azure bonus is an individual assessment, as clarified by the
course instructions. Earlier team-based Azure assignments in the
planning documents are superseded by this clarification.
MCP implementation remains separate from the core AWS release.

## 2. Architecture

### 2.1 Core AWS (v1.0-core-aws)

```
                       Internet
                          │ HTTP :80
                 ┌────────▼─────────┐
                 │ Internet Gateway │
                 └────────┬─────────┘
 VPC 10.0.0.0/16 (us-east-1)
 ┌─────────────────────────────────────────────────────────────────┐
 │ Public subnet 10.0.1.0/24 (us-east-1a, route to IGW)            │
 │  SG: TCP 80 from 0.0.0.0/0 · TCP 22 from admin /32 · no 5432    │
 │  ┌───────────────────────────────────────────────────────────┐  │
 │  │ EC2 t3.micro · Ubuntu 24.04 · 16 GB gp3 root (encrypted)  │  │
 │  │ IMDSv2 required, hop limit 2 · LabInstanceProfile (LabRole)│  │
 │  │  Docker Compose (internal bridge network)                 │  │
 │  │  ┌───────────────────┐        ┌────────────────────────┐  │  │
 │  │  │ app: FastAPI      │──5432─▶│ db: postgres:16-alpine │  │  │
 │  │  │ Jinja2, boto3     │        │ port not published     │  │  │
 │  │  │ :8000 → host :80  │        └───────────┬────────────┘  │  │
 │  │  │ non-root          │      /mnt/data/postgres (bind)     │  │
 │  │  └─────────┬─────────┘        ┌───────────▼────────────┐  │  │
 │  │            │                  │ EBS gp3 5 GB encrypted │  │  │
 │  │            │                  │ /mnt/data → snapshots  │  │  │
 │  └────────────┼──────────────────┴────────────────────────┘──┘  │
 │ Private subnet 10.0.2.0/24 (us-east-1a, no IGW route)           │
 └──────────────┼──────────────────────────────────────────────────┘
                │ boto3 via LabRole (optional S3 Gateway Endpoint)
        ┌───────▼──────────────────────────────────────────────┐
        │ S3 (private): Block Public Access, versioning,       │
        │ SSE-S3, TLS-only policy, 30-day old-version expiry   │
        │ reports/{id}/photo · backups/db-<timestamp>.sql      │
        └──────────────────────────────────────────────────────┘
```

No NAT Gateway and no Elastic IP.

### 2.2 Azure bonus (v1.1-azure-bonus)

The same Docker stack runs on an Azure Ubuntu 24.04 VM in one Resource Group: VNet `10.0.0.0/16` with public and private subnets, NSG (HTTP/HTTPS + admin /32 SSH), a Managed Disk at `/mnt/data` (with snapshot recovery), and a private Blob container `lostfound-photos` with SAS access. The app switches storage with `STORAGE_BACKEND=azure_blob`. Least-privilege RBAC is demonstrated on the storage account.

### 2.3 AI Agent & MCP bonus (v1.2-mcp-bonus)

```
 Claude (custom connector) ─┐
 Codex CLI ─────────────────┼─ HTTPS :443  https://<duckdns-domain>/mcp   Authorization: Bearer <token>
 Browser /assistant ────────┘          │
                           SG: 443 + admin /32 SSH only
                           ┌───────────▼───────────┐
                           │ Caddy (TLS, DNS-01)   │
                           └──┬─────────────────┬──┘
                       / → app:8000      /mcp → mcp:8001
                   ┌─────────▼────────┐   ┌──────▼───────────┐
                   │ FastAPI app      │◀──│ MCP server       │ calls /api/v1/* only
                   │ /api/v1 (Bearer) │   │ 4 typed tools    │ never the database
                   │ /assistant agent │──▶│ Streamable HTTP  │
                   └─────────┬────────┘   └──────────────────┘
                             ▼
                     PostgreSQL (unpublished)
```

Both bonuses are **decoupled** from the core. Plain `docker compose up` starts only the core app and database, with `MCP_ENABLED=false`, no Azure credentials and no LLM keys.

Authoritative diagrams live in [`docs/architecture/`](docs/architecture/).

### Design decisions at a glance

| Decision | Choice | Why |
|----------|--------|-----|
| Web framework | **FastAPI** + Jinja2 + SQLAlchemy | Resolves the Flask/FastAPI inconsistency in the Milestone A proposal ([ADR-004](docs/architecture/decisions/ADR-004-fastapi-instead-of-flask.md)) |
| Compute | One EC2 t3.micro in a public subnet | Fits Learner Lab limits and budget |
| Containers | app + db in Compose; mcp + caddy only in `compose.mcp.yaml` | Core stays standalone; bonuses are opt-in |
| Database storage | PostgreSQL 16 on a dedicated encrypted EBS volume | Survives container and instance replacement; snapshot-able |
| Photo storage | Pluggable: `local`, `s3`, `azure_blob` | Same app code on laptop, AWS and Azure |
| Credentials | LabRole via instance profile and IMDSv2 | No stored AWS keys anywhere |
| Backups | EBS snapshot **and** `pg_dump` to S3 | A snapshot of a running DB is only crash-consistent |
| MCP exposure | Caddy on 443, DNS-01 via DuckDNS | Port 80 can stay closed; no Elastic IP cost |

---

## 3. Tech stack

| Layer | Technology |
|-------|-----------|
| Language | Python 3.12 |
| Web | FastAPI on Uvicorn, Jinja2 templates, SQLAlchemy |
| Database | PostgreSQL 16 (`postgres:16-alpine`) |
| Cloud SDKs | boto3 (AWS), azure-storage-blob (Azure bonus) |
| MCP | Python MCP server, Streamable HTTP at `/mcp` (port 8001 internal) |
| Containers | Docker, Docker Compose (`compose.yaml`, `compose.mcp.yaml`), Caddy |
| Host | Ubuntu 24.04 LTS on EC2 t3.micro (1 GiB RAM) / Azure Linux VM |
| AWS | EC2, VPC, EBS gp3, S3, IAM (LabRole), optional S3 Gateway Endpoint |
| Azure | VM, VNet, NSG, Managed Disk, Storage Account (Blob), RBAC |
| Automation | Bash, AWS CLI v2, Azure CLI |
| DNS | DuckDNS (free subdomain for HTTPS) |
| Region | AWS `us-east-1` / `us-east-1a`; Azure region justified in the Azure report |

---

## 4. Repository layout

```
campus-lost-and-found/
├── app/                        # FastAPI app (Hana; routes/agent.py + assistant.html by Maryam)
│   ├── main.py, config.py, database.py, models.py, auth.py, validation.py, storage.py
│   ├── services/reports.py     #   business logic
│   ├── routes/                 #   pages.py, api.py, agent.py, health.py
│   ├── templates/              #   base, index, submit, detail, assistant
│   └── static/
├── mcp_server/                 # MCP server: server.py, Dockerfile, requirements.txt (Ali)
├── scripts/
│   ├── aws/network/            # VPC, subnets, EC2, SG, boundary tests, 443 SG (Jana)
│   ├── aws/storage/            # LabRole checks, EBS, S3 (Nour)
│   ├── aws/ops/                # restart/status, snapshot, pg_dump backup/restore, teardown (Maryam)
│   └── azure/{network,storage,ops}/   # Azure bonus scripts (Jana, Nour, Maryam)
├── tests/
│   ├── local/                  # pytest suite, local PostgreSQL + STORAGE_BACKEND=local (Hana)
│   └── aws/                    # T1–T8, recovery tests (Jowairya)
├── docs/
│   ├── architecture/           # diagrams (core, Azure, MCP), workflow mapping, ADRs (Noreen)
│   ├── conventions/            # AWS & Azure naming
│   ├── integration/            # shared technical contracts
│   ├── deployment/             # execution model and deployment runbook
│   ├── iam/                    # LabRole matrix, least-privilege policy (Nour)
│   ├── security/               # MCP security audit (Nour)
│   ├── docker/                 # optimization benchmarks, Azure deployment guide (Ali)
│   ├── cost/                   # pricing estimate, credit tracker (Maryam)
│   ├── evidence/{aws,azure,mcp}/  # redacted logs & screenshots from live runs (Noreen, Azure Operator)
│   └── reports/                # core report (Jowairya), AWS–Azure report (Jana + Nour draft, Noreen final), contribution log
├── Dockerfile, .dockerignore, compose.yaml   # core stack (Ali)
├── compose.mcp.yaml, compose.production.yaml # MCP bonus overlays (Ali, from feat/mcp-agent)
├── caddy/                      # Caddyfile, Caddyfile.production, DuckDNS Caddy build (Ali, MCP bonus)
├── .env.example                # app/container settings, no secrets
├── infra.env.example           # script settings (IDs, admin IP, domain), no secrets
├── CONTRIBUTING.md
└── README.md
```

---

## 5. Team, responsibilities and cloud execution model

All AWS work runs in **one AWS Academy Learner Lab account: Noreen's own**. No other member uses AWS directly. Teammates write and test their code, scripts and configs locally and push them to their branch. Noreen pulls them, runs them in the lab, and commits redacted logs and screenshots to `docs/evidence/`. One teammate with Azure for Students (recommended: **Jana**) is the **single Azure Operator** inside one Resource Group. Jowairya runs public and remote tests (browser, Claude, Codex, 401/403) from her own laptop.

| Member | ID | Lead area | Branch | Builds and pushes | Live cloud execution |
|--------|----|-----------|--------|-------------------|----------------------|
| Noreen Osama Youssry Abdelwahab | 23102386 | Solution Architect & Integrator | `main` (reviews, tags) | Core, Azure and MCP diagrams; 3 cited trade-offs; final edit of the AWS–Azure report | **Single AWS operator (her own account)**: all live AWS steps, deployment, logs, teardown |
| Jana Mohamed Elghanam | 23101867 | Compute & Networking | `infra/network` | AWS VPC/EC2/SG and boundary scripts; Azure VNet/VM; DuckDNS; 443 SG script; co-drafts AWS–Azure report | AWS run by Noreen; **recommended Azure Operator** |
| Nour Ahmed Rashad | 23101495 | Identity & Storage | `infra/storage-iam` | LabRole matrix, policy, EBS/S3 scripts; Azure Disk/Blob/RBAC; MCP security audit; co-drafts AWS–Azure report | AWS by Noreen; Azure by Azure Operator |
| Hana Sherif Abdelmoniem Mohamed Elanshassy | 23101499 | Application Development | `feat/application` | FastAPI app, UI, DB, storage layer (local/S3/Azure Blob adapter), scoped `/api/v1` | Deployed by Noreen (AWS) and Azure Operator |
| Ali Hassan Hezema | 23101422 | Docker & Deployment | `feat/docker` | Dockerfile, Compose, 2 optimizations, **MCP server** (`mcp_server/`), Caddy HTTPS, `compose.mcp.yaml` | Deployed by Noreen and Azure Operator |
| Maryam Mohamed Sameh | 23101479 | Automation & Cost | `infra/automation` | AWS/Azure CLI ops, S3 DB dumps, DuckDNS refresh, cost, teardown, **in-app `/assistant` AI agent** | Executed by Noreen and Azure Operator |
| Jowairya Mohamed Fahmy Mohamed Kassem | 23101379 | Testing & Documentation | `docs/testing` | T1–T8 tests, READMEs, reports, Git log, Azure & MCP demo videos | Internal AWS tests by Noreen; public & MCP tests by Jowairya |

Shared bonus branches: `feat/azure-bonus` and `feat/mcp-agent` (team). Tasks, dependencies and acceptance criteria are tracked as **GitHub Issues** grouped into **milestones**.

---

## 6. Phases, milestones and release gates

| Milestone | Phase | Exit gate |
|-----------|-------|-----------|
| M0 · Project setup & coordination | Setup | Repo, conventions, team onboarded, Claude/Codex access checked |
| M1 · Core AWS foundation (AWS Sync 1) | Phase 1 | Network, EC2, LabRole, EBS, S3 live |
| M2 · Core app & containers | Phase 1 | App passes local pytest; Compose stack runs locally |
| M3 · Core deployment & automation (AWS Sync 2) | Phase 1 | App on EC2, ops scripts verified |
| M4 · Core verification · v1.0-core-aws | Phase 1 | T1–T8 and dual DB recovery 100% verified; tag `v1.0-core-aws` |
| M5 · Azure bonus · v1.1-azure-bonus | Phase 2 | Report (4–6 pages) + 5–8 min video; `az group delete` run; tag `v1.1-azure-bonus` |
| M6 · AI Agent & MCP bonus · v1.2-mcp-bonus | Phase 3 | MCP diagram, README, 4-scene video, tokens hidden; tag `v1.2-mcp-bonus` |
| M7 · Final audit & teardown | Phase 4 | Zero secrets/PII, standalone `docker compose up` works, all cloud resources removed |

**No bonus branch merges to `main` before `v1.0-core-aws` is tagged.**

---

## 7. Development workflow

Full rules: [CONTRIBUTING.md](CONTRIBUTING.md).

1. Work on your area branch (e.g. `feat/application`); keep it up to date with `main`.
2. Commit with Conventional Commits: `feat(app): add report submission form (#10)`.
3. Open a PR from your branch to `main`; link issues with `Closes #n`.
4. Noreen reviews, checks for secrets, and merges with a **merge commit** (keeps each member's commits for the contribution log).
5. Noreen runs the merged scripts in the AWS lab and commits redacted evidence to `docs/evidence/aws/`.

### Run locally (once the app and Compose files exist)

```bash
cp .env.example .env          # fill in local values; .env is git-ignored
docker compose up --build     # core only: app + db, no AWS/Azure/LLM keys needed
# open http://localhost/health
```

Scripts read their settings from `infra.env` (`cp infra.env.example infra.env`).

---

## 8. Deployment plan (summary)

Details: [docs/deployment/deployment-strategy.md](docs/deployment/deployment-strategy.md).

1. **AWS Sync 1 (Noreen):** run Jana's network/EC2/SG scripts and Nour's LabRole/EBS/S3 scripts.
2. **AWS Sync 2 (Noreen):** deploy Hana's app with Ali's `compose.yaml`; run Maryam's restart and backup/restore scripts; run Jowairya's T1–T8 and recovery tests. Tag `v1.0-core-aws`.
3. **Azure Sync (Azure Operator):** VNet/NSG/VM, Managed Disk + snapshot recovery, Blob + SAS, RBAC, Docker Compose, 3+ `az` commands; then `az group delete`. Tag `v1.1-azure-bonus`.
4. **AWS Sync 3 (Noreen + Jowairya remote):** SG to 443 + admin SSH, deploy `compose.mcp.yaml`; remote tests with the in-app agent, Claude and Codex. Tag `v1.2-mcp-bonus`.
5. **Final audit & teardown:** `aws-teardown.sh`; confirm zero Azure Resource Groups.

**Estimated AWS cost:** $2.58 per 30 days at 50 active hours ($3.35 at 100 hours). See [docs/cost/](docs/cost/).

---

## 9. Ground rules

- **FastAPI everywhere.** Non-root on container port 8000; PostgreSQL 16 on the internal network with 5432 unpublished.
- **Core independence.** `docker compose up` must work with zero AI keys, zero Azure credentials and zero MCP containers.
- **Synthetic data only.** No real student data or photos, in the app, screenshots or videos.
- **Zero secrets in Git.** Never commit `.env`, `infra.env`, cloud keys, Azure connection strings, LLM API keys or Bearer tokens. Mask tokens in screenshots and videos.
- **Budget.** Everything fits 1 GiB RAM; zero Elastic IPs and zero NAT Gateways; teardown after evidence is captured.

---

## 10. Key documents

| Document | Purpose |
|----------|---------|
| [CONTRIBUTING.md](CONTRIBUTING.md) | Branches, release tags, commits, PRs, script conventions |
| [docs/integration/shared-configuration.md](docs/integration/shared-configuration.md) | Ports, env vars, schema, API, storage layout, hand-offs |
| [docs/conventions/naming.md](docs/conventions/naming.md) | AWS and Azure resource naming and tagging |
| [docs/deployment/deployment-strategy.md](docs/deployment/deployment-strategy.md) | Single-account execution model, sync gates, teardown |
| [docs/architecture/](docs/architecture/) | Diagrams, workflow mapping, ADRs |
| [docs/security/](docs/security/) | MCP security audit checklist |
