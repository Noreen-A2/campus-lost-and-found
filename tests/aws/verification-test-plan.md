# Verification Test Plan (Issue #19)

**Status:** IMPLEMENTED AND EXECUTED (results: `test-result-tables.md`) · **Branch:** `docs/testing` · **Owner:** Jowairya · **Blocks:** #21, #23

> **Source note.** Values come from the supplied copies of `shared-configuration.md`, `naming.md`, `deployment-strategy.md`, `CONTRIBUTING.md` and Project Plan v2 (16 Dec 2026). These copies are as supplied, not re-fetched from GitHub; a newer approved repo version wins and the change must be recorded here. The seven live GitHub issue descriptions (supplied 2026-12-17) and ADR-004 are used as authoritative.

## 1. Purpose and scope
Defines how the core AWS release gate (`v1.0-core-aws`) is verified by tests T1–T6. T7–T8 are specified in `t7-t8-recovery-test-plan.md` (issue #20) and are not duplicated here.

## 2. Execution model
| Test class | Runs where | Operator |
|---|---|---|
| Local logic (pytest, `STORAGE_BACKEND=local`) | Developer laptop | Hana / Jowairya |
| AWS-internal (S3, IAM, SG, EBS) | Learner Lab account | **Noreen** |
| Public tests T1–T4 (browser/HTTP) | Jowairya's laptop | Jowairya |
| AWS-internal tests T5–T6 (incl. external 5432 probe) | Noreen (Learner Lab / outside network) | Noreen; Jowairya may cross-check |

No credentials, tokens or account IDs are shared in chat or committed.

## 3. Shared contract (shared-configuration.md) values (plan v2)
us-east-1 / us-east-1a; Ubuntu 24.04 t3.micro; FastAPI on 8000 (host 80); `GET /health` 200 healthy / 503 unhealthy; PostgreSQL 16, 5432 unpublished; max upload 5 MB (413); non-JPEG/PNG (400); invalid edit code (403); data at `/mnt/data`, DB at `/mnt/data/postgres`; private S3 (Block Public Access, versioning, SSE-S3, TLS-only, 30-day old-version expiry); object key `reports/{id}/photo`; `restart: unless-stopped` for `app` and `db` (shared-configuration §3). Actual `compose.yaml` not yet written: verify when delivered (#14).

## 4. Entry criteria
Issues #11, #12, #14, #6, #7, #8 delivered and deployed by Noreen (see `../../dependency-matrix.md`).

## 5. Acceptance criteria (issue #19)
Every test has steps, expected result, actual result and evidence; every failure has a linked bug issue. Deliverables: executable scripts under `tests/aws/` and result tables (`test-result-tables.md`).

## 5a. Exit criteria
All T1–T6 executed, results and redacted evidence filled in, defects triaged, review by Noreen. T1–T8 were executed on 2026-12-19; PASS/FAIL is recorded only in `test-result-tables.md`, from the logs. Noreen's review is pending.

## 6. Approach
1. Local pytest by Hana covers validation logic (not owned by this plan).
2. Documented procedures (`t1-t6-test-cases.md`) are run later against deployment.
3. Script specifications (`t1-t6-script-specifications.md`) describe what future scripts in `tests/aws/` must do. No scripts are written now.
4. Results are recorded in `test-result-tables.md`; defects via `../../defect-report-template.md`.

## 7. Risks
Single AWS operator bottleneck; 4-hour lab session expiry changes the public IP; route paths are fixed in shared-configuration §6.1 (see test cases).

## 8. Status legend
READY FOR IMPLEMENTATION · PENDING IMPLEMENTATION · PENDING DEPLOYMENT · NOT RUN · BLOCKED · PENDING EVIDENCE · PENDING REVIEW
