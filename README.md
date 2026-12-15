# Campus Lost and Found

> CSE363 Cloud Computing project, Alamein International University (Faculty of Computer Science & Engineering).
> A containerized web application on AWS that gives students one searchable place to report lost and found items.

**Status:** Phase 0, project setup and coordination. No application code or AWS resources exist yet.

---

## 1. Problem and goal

Lost belongings are hard to recover on campus because reports are scattered across group chats and noticeboards. Chat posts get buried, noticeboards cannot be searched, and many posts have no photo, so a finder cannot verify a match.

Campus Lost and Found gives students one searchable place to post lost or found items with a description, location and photo, and to mark an item as claimed.

### Users

| User | What they do |
|------|--------------|
| Student who lost an item | Posts a *lost* report |
| Student who found an item | Posts a *found* report and searches open lost reports |
| Lost-property coordinator (optional) | Closes resolved listings |

Login is **out of scope** for the MVP. Each report gets an **edit code** for later updates. The team uses **synthetic test data and photos only**.

### Key workflows

1. **Submit and update a report.** A student posts a lost or found item (description, campus location, date, optional synthetic contact note) and uploads a photo. The server validates the photo (JPEG/PNG, at most 5 MB), stores it in the private S3 bucket, and saves the metadata and S3 key in PostgreSQL on the EBS volume. The student receives a report ID and edit code, and can later replace the photo (a new version of the same S3 key) or mark the report as claimed.
2. **Search and match.** A student filters open reports by keyword, campus location, or type (lost/found) and opens a listing. The app reads details from PostgreSQL and serves the photo from S3 through LabRole. Serving photos through the app avoids presigned URLs expiring when the 4-hour Learner Lab session resets. A short-lived presigned URL is still demonstrated during storage testing.

---

## 2. Architecture

```
                    Internet
                       │  HTTP :80
              ┌────────▼─────────┐
              │ Internet Gateway │
              └────────┬─────────┘
   Custom VPC (us-east-1)          Public subnet (us-east-1a)
   ┌───────────────────────────────────────────────────────────┐
   │  Security group: allow 80 from 0.0.0.0/0, 22 from team IPs │
   │  ┌──────────────────────────────────────────────────────┐ │
   │  │ EC2 t3.micro · Ubuntu 24.04 LTS · IMDSv2 (hop limit 2)│ │
   │  │ Instance profile: LabInstanceProfile (LabRole)        │ │
   │  │                                                        │ │
   │  │  Docker Compose                                        │ │
   │  │  ┌──────────────────┐   internal   ┌────────────────┐ │ │
   │  │  │ app (FastAPI,    │───bridge────▶│ db (PostgreSQL │ │ │
   │  │  │ Jinja2, boto3)   │   network    │ 16), 5432 not  │ │ │
   │  │  │ :8000 → host :80 │              │ published      │ │ │
   │  │  │ non-root user    │              └───────┬────────┘ │ │
   │  │  └────────┬─────────┘                      │ bind mount│ │
   │  │           │                  /mnt/data/postgres        │ │
   │  └───────────┼──────────────────────────────┼────────────┘ │
   │              │                    ┌──────────▼───────────┐ │
   │              │                    │ EBS gp3 5 GB, encrypted│ │
   │              │                    │ mounted at /mnt/data  │ │
   │              │                    │ → encrypted snapshots │ │
   │              │                    └──────────────────────┘ │
   └──────────────┼─────────────────────────────────────────────┘
                  │ boto3 via LabRole (optional S3 gateway endpoint)
          ┌───────▼──────────────────────────────────────────┐
          │ S3 bucket (private): Block Public Access,         │
          │ versioning, default encryption, TLS-only policy,  │
          │ 30-day expiry for noncurrent versions             │
          │ • reports/<report_id>/photo  (photos)             │
          │ • backups/db/<timestamp>.dump (pg_dump copies)    │
          └───────────────────────────────────────────────────┘
```

The authoritative diagram lives in [`docs/architecture/`](docs/architecture/) and is owned by the Solution Architect.

### Design decisions at a glance

| Decision | Choice | Why |
|----------|--------|-----|
| Web framework | **FastAPI** + Jinja2 templates | Resolves the Flask/FastAPI inconsistency in the proposal; async, built-in validation, OpenAPI docs |
| Compute | One EC2 t3.micro in a public subnet | Fits Learner Lab limits and budget |
| Containers | Two containers (app, db) via Docker Compose | Separation of concerns, independent health checks and restarts |
| Database storage | PostgreSQL 16 on a dedicated encrypted EBS volume | Survives container and instance replacement; snapshot-able |
| Photo storage | Private, versioned S3 bucket | Durable object storage; versioning gives photo history |
| Credentials | LabRole via instance profile and IMDSv2 | No stored access keys anywhere |
| Photo delivery | Streamed through the app | Avoids presigned URL expiry at lab reset |
| Backups | EBS snapshot **and** `pg_dump` copied to S3 | A snapshot of a running DB is only crash-consistent |

Trade-off write-ups (EBS vs S3, single vs multiple containers, base image and subnet placement) go in [`docs/architecture/decisions/`](docs/architecture/decisions/).

---

## 3. Tech stack

| Layer | Technology |
|-------|-----------|
| Language | Python 3.12 |
| Web framework | FastAPI, served by Uvicorn |
| Templates / UI | Jinja2 (server-rendered HTML) |
| AWS SDK | boto3 |
| Database | PostgreSQL 16 |
| Containers | Docker, Docker Compose (`compose.yaml`) |
| Host OS | Ubuntu 24.04 LTS on EC2 t3.micro |
| AWS services | EC2, VPC, EBS (gp3), S3, IAM (LabRole), optional S3 gateway endpoint |
| Automation | AWS CLI v2, Bash |
| Region | `us-east-1` (N. Virginia), AZ `us-east-1a` |

---

## 4. Repository layout

```
campus-lost-and-found/
├── app/                  # FastAPI application (Hana)
│   ├── src/              #   Python package
│   ├── templates/        #   Jinja2 templates
│   └── static/           #   CSS, images
├── docker/               # Dockerfile, .dockerignore notes, image optimization log (Ali)
├── compose.yaml          # (to be added by Ali in the repo root)
├── infra/
│   ├── network/          # VPC, subnets, route tables, IGW, security groups (Jana)
│   └── compute/          # EC2 launch config, user data, IMDSv2 settings (Jana)
├── iam/                  # LabRole permission matrix, denied-action test, target least-privilege policy (Nour)
├── storage/
│   ├── ebs/              # Volume, mount, snapshot and restore runbooks (Nour)
│   └── s3/               # Bucket configuration: BPA, versioning, encryption, TLS policy, lifecycle (Nour)
├── scripts/              # Reusable AWS CLI scripts: restart, status, IP check, backup, teardown (Maryam)
├── tests/
│   └── verification/     # T1–T8 verification and container-failure recovery evidence (Jowairya)
├── docs/
│   ├── architecture/     # Diagram, workflow mapping, design decisions (Noreen)
│   ├── conventions/      # Git workflow and AWS naming conventions (shared)
│   ├── integration/      # Shared technical configuration and interface contracts (shared)
│   ├── deployment/       # Deployment strategy and runbook (shared)
│   ├── cost/             # Pricing estimate and credit tracking (Maryam)
│   └── report/           # Technical report and Git contribution log (Jowairya)
├── .github/              # PR template, issue templates, CODEOWNERS
├── .env.example          # All configuration keys, no secrets
├── CONTRIBUTING.md       # Branching, commits, pull requests
└── README.md
```

Each folder has its own `README.md` describing its owner, scope and expected deliverables.

---

## 5. Team and responsibilities

| Member | Student ID | Lead area | Owns | Responsibilities |
|--------|-----------|-----------|------|------------------|
| Noreen Osama Youssry Abdelwahab | 23102386 | Solution Architect / Researcher (team lead) | `docs/architecture/`, conventions | Map both workflows to AWS, own the architecture diagram, document three cited design trade-offs (EBS vs S3, single vs multiple containers, base image and subnet placement), review cross-cutting PRs |
| Jana Mohamed Elghanam | 23101867 | AWS Compute & Networking | `infra/` | Provision EC2, custom VPC, subnets, route tables, Internet Gateway, security groups; run allowed and blocked boundary tests |
| Nour Ahmed Rashad | 23101495 | Identity & Storage | `iam/`, `storage/` | Attach LabRole, build the IAM permission matrix and denied-action test, mount EBS with snapshot and restore, configure the versioned private S3 bucket |
| Hana Sherif Abdelmoniem Mohamed Elanshassy | 23101499 | Application Development | `app/` | Build the FastAPI app: report form, search, S3 photo upload, health check |
| Ali Hassan Hezema | 23101422 | Docker & Deployment | `docker/`, `compose.yaml` | Write the Dockerfile, `.dockerignore`, and `compose.yaml` (health checks, restart policy, EBS bind mount); deliver two measured image/runtime optimizations |
| Maryam Mohamed Sameh | 23101479 | Automation & Cost | `scripts/`, `docs/cost/` | Reusable AWS CLI scripts (3+ operations across EC2, EBS, S3) for restart and status checks; maintain Pricing Calculator estimate; track credits; run teardown |
| Jowairya Mohamed Fahmy Mohamed Kassem | 23101379 | Testing & Documentation | `tests/`, `docs/report/` | Run verification tests T1–T8 and the container-failure recovery; compile README, technical report, and individual Git contribution log |

Tasks, dependencies and acceptance criteria for each member are tracked as **GitHub Issues**, grouped into **milestones**.

---

## 6. Milestones

| Milestone | Goal |
|-----------|------|
| **M0 · Project setup & coordination** | Repository, conventions, shared configuration, architecture baseline, environment decision |
| **M1 · AWS foundation** | VPC and networking, EC2, LabRole/IAM, EBS volume, S3 bucket |
| **M2 · Application & containers** | FastAPI app, Dockerfile, `compose.yaml`, local end-to-end run |
| **M3 · Deployment & automation** | Deploy to EC2, CLI scripts, backups (snapshot + `pg_dump` to S3), cost tracking |
| **M4 · Verification & documentation** | T1–T8, recovery tests, boundary tests, technical report, teardown |

---

## 7. Development workflow

Full rules are in [CONTRIBUTING.md](CONTRIBUTING.md). Summary:

1. Pick up your issue; move it to *In progress*.
2. Branch from `main`: `<type>/<issue-number>-<short-description>`, for example `feat/12-report-form`.
3. Commit with [Conventional Commits](https://www.conventionalcommits.org/): `feat(app): add report submission form (#12)`.
4. Push and open a pull request using the template; link the issue with `Closes #12`.
5. At least **one approving review** (plus the area owner for cross-cutting changes); CI and checklist green.
6. **Squash-merge** into `main`, delete the branch.

`main` is always deployable. Nobody pushes directly to `main`.

### Run locally (once the app and compose file exist)

```bash
cp .env.example .env        # fill in local values; .env is git-ignored
docker compose up --build
# open http://localhost
```

---

## 8. Deployment plan

The deployment is designed to work in **either** of two environment models, because the team currently has **seven separate AWS Academy Learner Labs** and is exploring whether one shared environment is possible. See [docs/deployment/deployment-strategy.md](docs/deployment/deployment-strategy.md).

| Model | How it works |
|-------|--------------|
| **A. Per-member labs (current)** | Each member deploys infrastructure for their own tests in their own lab, using the same scripts and naming convention with their own `ENV_NAME` (e.g. `dev-jana`). One designated **integration lab** hosts the full stack for demos and the T1–T8 run. |
| **B. Shared environment (if approved)** | One account hosts the single `shared` environment; members operate it with the same scripts. No code changes needed, only `ENV_NAME` and account values. |

Principles that keep both options open:

- **Everything as code in Git.** No console-only configuration; every resource is created by a script or documented CLI command.
- **No account-specific values in code.** Account ID, bucket name, public IP and environment name come from `.env` / script variables.
- **Credentials only through LabRole.** No access keys in files, images or commits.
- **Restart-safe.** Lab sessions stop EC2 after 4 hours and the public IP changes; restart and IP-check scripts handle this.
- **Clean teardown.** A checklist removes EC2, unattached EBS volumes, snapshots, and S3 objects **and versions**.

High-level deployment order:

1. Network (VPC, subnet, route table, IGW, security group)
2. Storage and identity (S3 bucket hardening, LabInstanceProfile, EBS volume)
3. EC2 instance (Ubuntu 24.04, IMDSv2 hop limit 2, encrypted volumes) with Docker installed
4. Mount EBS at `/mnt/data`, clone repo, create `.env`, `docker compose up -d`
5. Verify health checks, boundary tests, and T1–T8
6. Snapshot + `pg_dump` to S3; monitor credits; teardown when done

**Estimated cost:** about **$2.58 per 30 days** for 50 lab hours (see [docs/cost/](docs/cost/)).

---

## 9. Security rules

- Never commit credentials, `.env` files, keys (`*.pem`), AWS config, or real personal data.
- Use **synthetic** test data and photos only.
- S3 Block Public Access stays **on**. Photos are served through the app.
- PostgreSQL port 5432 is **never published** to the host or the internet.
- Edit codes are stored **hashed**, never in plain text.

---

## 10. Key documents

| Document | Purpose |
|----------|---------|
| [CONTRIBUTING.md](CONTRIBUTING.md) | Branch naming, commit conventions, PR guidelines |
| [docs/integration/shared-configuration.md](docs/integration/shared-configuration.md) | Ports, env vars, S3 key layout, DB schema contract, health checks |
| [docs/conventions/aws-naming.md](docs/conventions/aws-naming.md) | AWS resource naming and tagging |
| [docs/deployment/deployment-strategy.md](docs/deployment/deployment-strategy.md) | Per-member vs shared environment, deployment order |
| [docs/architecture/](docs/architecture/) | Diagram, workflow mapping, design decisions |
| [docs/cost/](docs/cost/) | Cost estimate and credit tracking |
