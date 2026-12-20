# Campus Lost and Found (README DRAFT – issue #21)

> **Superseded in part.** The root `README.md` now holds the final results section; sections below marked **[PENDING]** are historical placeholders. Keep this file as the merge source only.
>
> **Draft.** The repository already has a Phase 0 `README.md` (sections 1–10: problem, architecture, stack, layout, team, milestones, workflow, deployment, ground rules, key documents). Do not overwrite it; merge this draft by hand, keeping existing content and adding the missing sections (prerequisites, local setup, persistence, S3, testing, recovery, troubleshooting, cleanup). Issue #21 requires setup, architecture, deployment and testing coverage. Sections marked **[PENDING]** depend on implementation and contain no verified commands. Framework is **FastAPI** (ADR-004, accepted 2026-12-15).

## 1. Project overview
CSE363 Cloud Computing project, Alamein International University: a web app for reporting and finding lost items on campus, deployed on AWS Academy Learner Lab (plus optional Azure and MCP bonuses). Synthetic data only.

## 2. Features *(planned)*
Lost/found reports; keyword, location, type and status search; JPEG/PNG photos ≤ 5 MB; one-time 8-character edit code; coordinator close via `COORDINATOR_CODE`; `claimed` status; `/health`.

## 3. Architecture
VPC 10.0.0.0/16 in us-east-1a; EC2 t3.micro running FastAPI and PostgreSQL 16 containers; encrypted EBS for DB; private versioned S3 for photos. Diagram: `docs/` **[PENDING #1]**.

## 4. Technology stack
Python 3.12, FastAPI, Jinja2, SQLAlchemy, boto3, PostgreSQL 16, Docker/Compose, AWS (EC2, VPC, EBS, S3, IAM).

## 5. Repository structure
`app/`, `mcp_server/`, `scripts/{aws,azure}/`, `tests/{local,aws}/`, `docs/{iam,security,cost,evidence,reports}/`, root: `Dockerfile`, `compose.yaml`, `compose.mcp.yaml`, `Caddyfile`, `.env.example`, `infra.env.example`.

## 6. Prerequisites
Docker + Compose; Python 3.12 for local tests; for AWS steps an AWS Academy Learner Lab account (operated by Noreen only).

## 7. Environment configuration
Copy `.env.example` → `.env` and `infra.env.example` → `infra.env` (never commit). Core variables: `DATABASE_URL`, `POSTGRES_*`, `STORAGE_BACKEND`, `LOCAL_STORAGE_DIR`, `MAX_UPLOAD_MB`, `COORDINATOR_CODE`, `AWS_REGION`, `S3_BUCKET_NAME`.

## 8. Local setup **[PENDING #10–#14]**
Local run with `STORAGE_BACKEND=local`. Exact commands pending verification.

## 9. Docker deployment **[PENDING #13–#14]**
`docker compose up` should start the core with no AI keys, Azure credentials or MCP containers (`MCP_ENABLED=false`). Verification pending.

## 10. AWS deployment **[PENDING #22–#23]**
Executed by Noreen from committed scripts; runbooks in `scripts/aws/`.

## 11. Database persistence
PostgreSQL data in `/mnt/data/postgres` on 5 GB encrypted gp3 EBS. Verified in T7/T8 (2026-12-19).

## 12. S3 storage
Private bucket, Block Public Access, versioning, SSE-S3, TLS-only; app proxies photos; key `reports/{id}/photo`.

## 13. Security
IAM LabRole, no static keys, SG 80 + admin /32 SSH, DB port unpublished, upload validation, secrets never in Git. See `docs/iam/`, `docs/security/`.

## 14. Testing
Local: pytest in `tests/local/`. AWS: T1–T8, see `tests/aws/verification-test-plan.md`. Status: **executed 2026-12-19, all passed** (`tests/aws/test-result-tables.md`; logs in `docs/evidence/aws/sync2-logs/`).

## 15. Backup and recovery
EBS snapshot and S3 `pg_dump` paths; see `tests/aws/t7-t8-recovery-test-plan.md`. Verified 2026-12-19: T8-A (EBS snapshot, 94 s) and T8-B (S3 dump, 6 s).

## 16. Troubleshooting **[PENDING]**
Planned entries: public IP changes after lab restart; 4-hour session expiry; container memory limits; HTTP 400/413/403 meanings.

## 17. Documentation references
Core report `docs/reports/core-technical-report.md`; Git log `docs/reports/git-contribution-log.md`; evidence `docs/evidence/`.

## 18. Cleanup
Full teardown by Noreen via `aws-teardown.sh` after evidence capture **[PENDING #43]**.
