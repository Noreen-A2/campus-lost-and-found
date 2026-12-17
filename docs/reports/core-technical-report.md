# Campus Lost and Found – Core Technical Report (DRAFT)

**Course:** CSE363 Cloud Computing · **Issue:** #21 · **Status:** PENDING IMPLEMENTATION / PENDING REVIEW
**Convention:** *[PLANNED]* = from the project plan v2, not yet built or verified. *[VERIFIED]* = only after evidence exists in `docs/evidence/aws/`. Currently **nothing is verified**. No measurements, costs or test outcomes appear except plan-stated estimates, labelled as such.
**Framework:** FastAPI throughout (ADR-004, accepted 2026-12-15, corrects the Milestone A proposal that listed "Build the Flask app"; the report must note this correction).

## 1. Project objectives
Deliver a web app where students report lost/found items, deployed on AWS Academy Learner Lab with persistence, security and recovery, within budget. *[PLANNED]*

## 2. Problem definition
Campus lost items are reported informally. The system provides searchable reports, photo upload, edit-code ownership and coordinator closure, using synthetic data only.

## 3. Architecture *[PLANNED]*
VPC 10.0.0.0/16; public subnet 10.0.1.0/24 (IGW), private 10.0.2.0/24 (no IGW route), us-east-1a; one Ubuntu 24.04 t3.micro (IMDSv2, hop limit 2); FastAPI + PostgreSQL 16 in Docker Compose; 5 GB encrypted gp3 EBS for DB; private versioned S3 for photos; LabInstanceProfile/LabRole. Diagram: Noreen (#1, #2). _Insert diagram here – PENDING._

## 4. AWS infrastructure *[PLANNED]*
Scripts by Jana (#4–6), Nour (#7–9); zero NAT Gateways, zero Elastic IPs; run by Noreen. Verified status: PENDING DEPLOYMENT.

## 5. Application implementation *[IMPLEMENTED: merged to `main` in PR 49; NOT yet verified by T1–T8]*
Submission forms are `multipart/form-data` posted to `POST /submit`. Exactly 5 MB (5,242,880 bytes) is accepted; one byte more returns 413 (per reviewer; to be confirmed by T2.4/T2.5).
### 5.1 FastAPI
Port 8000 non-root, Jinja2 UI, SQLAlchemy, `GET /health` (200/503), edit-code (SHA-256 stored), `COORDINATOR_CODE`, 5 MB streamed limit (413), magic-byte JPEG/PNG check (400).
### 5.2 PostgreSQL
Version 16, internal network only, table `reports` (schema in plan §3.4), data at `/mnt/data/postgres`.

## 6. Docker *[PLANNED]*
`python:3.12-slim` non-root image; `compose.yaml` with memory limits for the 1 GiB host. Two measured optimizations (#15): _results PENDING – do not fill without Ali's measurements._

## 7. Storage
### 7.1 S3 *[PLANNED]*
Private, Block Public Access, versioning, SSE-S3, TLS-only, 30-day old-version expiry, proxied photos, presigned helper.
### 7.2 EBS *[PLANNED]*
Encrypted 5 GB gp3, ext4, `/mnt/data` in fstab, snapshot and restore.

## 8. IAM *[PLANNED]*
LabRole permission matrix, least-privilege policy scoped to the bucket, denied `iam:CreateUser` check; no static keys on the instance.

## 9. Networking and security *[PLANNED]*
SG: TCP 80 public, TCP 22 admin /32 only, no 5432 rule; IMDSv2; unpublished DB port; Bearer/MCP security belongs to the bonus report.

## 10. Automation *[PLANNED]*
Maryam's scripts: restart/status, EBS snapshot, S3 dump/restore, teardown. Conventions: `set -euo pipefail`, `infra.env`.

## 11. Verification tests
Plan: `tests/aws/verification-test-plan.md`. Results: **NOT RUN**. Table to be copied from `test-result-tables.md` after execution. _No outcomes may be written until evidence exists._

## 12. Recovery testing
T7 container failure and T8 dual recovery (EBS snapshot, S3 dump): **NOT RUN**. Timings: PENDING EVIDENCE.

## 13. Cost analysis
Plan-stated estimates only (Maryam, #18, Pricing Calculator): $2.58/month at 50 h, $3.35/month at 100 h, $6.98/month baseline. *Itemised plan estimate (docs/cost): EC2 t3.micro 50 h × $0.0104 = $0.52; EBS gp3 21 GB × $0.08 = $1.68; snapshot 2 GB × $0.05 = $0.10; S3 $0.03; public IPv4 50 h × $0.005 = $0.25; total $2.58. Calculator baseline $6.98 (defaults IPv4 to 730 h). These are estimates, to be re-confirmed against the calculator and actual credits (#18).* Weekly credit balances: PENDING (from Noreen).

## 14. Engineering trade-offs
Three cited trade-offs (EBS vs S3, single vs multiple containers, base image and subnet placement) are owned by Noreen (#2). _PENDING – insert with citations._

### 14.1 Architecture decision records (required by #21)
| ADR | Topic | Status |
|---|---|---|
| ADR-001 | EBS vs S3 | PENDING (Noreen) |
| ADR-002 | Single vs multiple containers | PENDING |
| ADR-003 | Base image and subnet placement | PENDING |
| ADR-004 | FastAPI instead of Flask: FastAPI + Jinja2 + Uvicorn; Pydantic validation and multipart handling support the JPEG/PNG and 5 MB checks; fits a t3.micro with one worker | Accepted 2026-12-15 |

Use `ADR-000-template` structure when summarising.

## 15. Risks
Single AWS operator; 4-hour lab expiry and changing IP; 1 GiB RAM; secrets leakage. Mitigations per plan §9.

## 16. Limitations
Learner Lab session limits; single AZ and single instance (no HA); synthetic data; evidence limited to what was captured.

## 17. Conclusion
_PENDING – write only after T1–T8 results and review._

## 18. References
Project Plan v2 (16 Dec 2026); AWS documentation links to be added by authors of #2 and #18; ADR-004.

## Review
Reviewer: Noreen – **PENDING REVIEW** (required before `v1.0-core-aws`). Blocks #41.
