# T1–T6 Test Case Matrix (Issue #19)

**Status:** executed 2026-12-19; actual results, status and evidence links are recorded in `test-result-tables.md` (this file keeps the case definitions). Routes come from shared-configuration §6.1: `GET /`, `GET/POST /submit`, `GET /reports/{id}`, `GET|POST /reports/{id}/photo`, `POST /reports/{id}/claim`, `GET /health`. Forms are submitted as `multipart/form-data` to `POST /submit` (confirmed by reviewer; app merged to `main` in PR 49). Synthetic data only. Evidence files go in `docs/evidence/aws/` (naming in `../../evidence-collection-plan.md`).

**Run ownership (issue #19):** T1–T4 Jowairya (public); T5–T6 Noreen (AWS-internal). "Status" was set to PASS/FAIL only after execution.

Common fields for every test (**Actual result, Status, Evidence link, Related bug issue**) live in `test-result-tables.md`; no defects were left open.

## T1 – Health and report creation
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T1.1 | Health endpoint OK | Plan §4.4 `/health` | Stack running, DB up | #14 | 1. Request `GET /health` on the public host (port 80). 2. Record status and body. | HTTP 200 |
| T1.2 | Health reports DB failure | `/health` runs `SELECT 1`, 503 on failure | Done in T7 window only | #14, #20 | Covered by T7.5 observation; do not stop DB here. | 503 while DB down (observe, don't force here) |
| T1.3 | Create synthetic report | §4.4 submission workflow | Synthetic payload prepared | #11, #14 | 1. Submit lost/found report via `POST /submit` with required fields (type, title, description, location, date). 2. Record returned ID and 8-char edit code. 3. Open detail page. | Report created; ID and one-time edit code shown; detail page renders |

## T2 – Upload validation
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T2.1 | Valid JPEG/PNG ≤ 5 MB accepted | 5 MB limit, JPEG/PNG | Small synthetic image | #11, #8 | Submit report with valid image | Accepted; photo stored at `reports/{id}/photo` |
| T2.2 | Spoofed/non-image rejected | Magic-byte check | File with `.jpg` name but non-image bytes | #11 | Submit with spoofed file | HTTP 400 |
| T2.3 | Oversized rejected | Streamed 5 MB limit | Synthetic file > 5 MB | #11 | Submit oversized file | HTTP 413 |
| T2.4 | Exact boundary accepted | 5 MB limit | File of exactly 5 MB (5,242,880 bytes) | #11 | Submit | Accepted (exactly 5 MB is allowed) |
| T2.5 | One byte over rejected | 5 MB limit | File of 5,242,881 bytes | #11 | Submit | HTTP 413 |

## T3 – Search and authorization
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T3.1 | Keyword search | ILIKE keyword | ≥3 synthetic reports with distinct titles | #12 | Search by keyword | Only matching reports listed |
| T3.2 | Location / type / status filters | Filters; status default `open` | Mixed open/claimed reports | #12 | Apply each filter, and none | Results match; default shows open only |
| T3.3 | Invalid edit code | 403 on wrong code | Existing report | #11 | Attempt `POST /reports/{id}/photo` or `/claim` with wrong code | HTTP 403; report unchanged |

## T4 – Versioning and claim
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T4.1 | Same-key photo replacement creates new S3 version | Same key `reports/{id}/photo` triggers versioning | Report with photo; bucket versioned; Noreen CLI access | #8, #11 | 1. List object versions. 2. Replace photo via `POST /reports/{id}/photo` (edit code required). 3. List versions again. | Version count +1, same key; latest differs |
| T4.2 | Claim with valid edit code | Close via edit code | Open report, known code | #11 | `POST /reports/{id}/claim` with correct edit code | Status `claimed` |
| T4.3 | Claim with `COORDINATOR_CODE` | Coordinator close | Open report; code set on EC2 `.env` (never shown) | #11, #14 | `POST /reports/{id}/claim` with `COORDINATOR_CODE` | Status `claimed` |
| T4.4 | Claim with wrong coordinator code | 403 | Open report | #11 | Use wrong code | HTTP 403 |

## T5 – S3 and data-plane security
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T5.1 | Block Public Access on | Private bucket | Bucket exists | #8 | Noreen reads BPA config | All four BPA settings true |
| T5.2 | Direct anonymous object access denied | Private bucket | Known object URL (redacted) | #8 | Unauthenticated GET of object URL | HTTP 403 (record actual) |
| T5.3 | Bucket hardening | Versioning, SSE-S3, TLS-only, 30-day expiry | Bucket exists | #8 | Read each config | Matches plan |
| T5.4 | Photo proxied via app | Proxy with `Cache-Control: no-store` | Report with photo | #10 | Fetch `GET /reports/{id}/photo` in browser; inspect headers | Image served; `no-store` present |
| T5.5 | App uses LabRole, no static keys | Zero static keys | EC2 running | #7, #14 | Confirm `.env` holds no AWS keys (redacted listing of variable *names*) and photo upload works | No key variables; upload succeeds |
| T5.6 | Presigned URL | Presigned helper | Known object | #8 | Generate URL via Nour's script; open in browser before and after expiry | Works until expiry, then denied |

## T6 – Network and IAM boundaries
| ID | Objective | Requirement | Preconditions | Dependencies | Steps | Expected result |
|---|---|---|---|---|---|---|
| T6.1 | 5432 unreachable externally | Unpublished DB, no SG rule | EC2 public IP known | #6, #14 | From a machine outside AWS (run by Noreen; Jowairya may cross-check) probe TCP 5432 | Connection refused/timeout |
| T6.2 | Only 80 and admin /32 SSH open | SG design | SG exists | #6 | Noreen runs boundary tests | No other inbound rules |
| T6.3 | IAM create-user denied | Least privilege | LabRole session (Noreen) | #7 | Run Nour's denied-IAM script | AccessDenied (record actual) |
| T6.4 | No NAT/EIP | Budget rule | Network built | #6 | List NAT gateways and EIPs | Zero |

## Existing scripts to reuse (Nour, #7/#8; run by Noreen)
| Test | Existing script | Notes |
|---|---|---|
| T5.5 | `test-labrole-s3-access.sh <bucket> --container` (on EC2) | No static keys, IMDSv1 → 401, caller is LabRole, put/get, container check |
| T5.2 / T5.3 | `test-s3-security.sh` | Anonymous 403; signed HTTPS 200 vs same signed request over HTTP denied (TLS-only) |
| T5.6 | `test-presigned-url.sh` | 60 s URL works, then 403 after 65 s wait |
| T4.1 (S3 side) | `test-s3-versioning.sh` | Two uploads to `reports/test/photo` give 2+ versions; the app-driven same-key replace via `POST /reports/{id}/photo` is still tested separately |
| T6.3 | `test-denied-iam.sh` | `iam:CreateUser` AccessDenied (account IDs redacted) |
| Cleanup | `cleanup-s3-test-objects.sh` | Run after evidence is saved; removes only `reports/test/` versions |
Do not duplicate these; reference their redacted output as evidence. Temporary photo URL via the app is `POST /reports/{id}/temp-url` (edit code or coordinator code, form field `edit_code`).

## T7–T8
See `t7-t8-recovery-test-plan.md` (issue #20).
