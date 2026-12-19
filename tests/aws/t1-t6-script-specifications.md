# T1–T6 Script Specifications (Issue #19)

**Status:** IMPLEMENTED, NOT RUN ON AWS. The scripts now exist in `tests/aws/` (`bash -n` and `shellcheck -S warning` clean). T1, T2, T3 and the header part of T5.4 were run against a local copy of the merged app (SQLite, `STORAGE_BACKEND=local`) to debug the scripts only; that is not test evidence. T4, T5.1-T5.3/T5.5/T5.6 and T6 need the AWS lab (Noreen). Every test result stays **NOT RUN** until executed on the deployed stack.

## General rules (CONTRIBUTING.md §4)
- Bash scripts: shebang `#!/usr/bin/env bash` and `set -euo pipefail`; load values from untracked `infra.env` documented in `infra.env.example`.
- Progress logs using `[step] ...`, `[ok] ...`, `[error] ...`, suitable as evidence.
- Header comment: purpose, required `infra.env` keys, example usage, expected output.
- Safe to re-run where possible; destructive steps ask for confirmation.
- Never print tokens, edit codes (mask after the first run), account IDs, public IPs, presigned signatures.
- Synthetic data only; clean up created reports where possible.
- Must pass `bash -n` and `shellcheck` before PR.
- Exit non-zero on any failed check.

## Spec table
| Future script (proposed name) | Covers | Runs on | Inputs (from `infra.env`) | Outputs | Redaction |
|---|---|---|---|---|---|
| `t1_health_and_create` | T1.1, T1.3 | Jowairya laptop | `APP_BASE_URL` | Log with status codes | IP replaced with `<EC2_PUBLIC_IP>` |
| `t2_upload_validation` | T2.1–T2.5 | Jowairya laptop | `APP_BASE_URL`, synthetic file paths | Status code per case | same |
| `t3_search_and_auth` | T3.1–T3.3 | Jowairya laptop | `APP_BASE_URL` | Result counts, status codes | edit codes masked |
| `t4_versioning_claim` | T4.1–T4.4 | Noreen (needs S3 CLI) | `S3_BUCKET_NAME`, `AWS_REGION`, `APP_BASE_URL`, `COORDINATOR_CODE` (env only) | Version listings before/after | version IDs may be truncated |
| `t5_s3_security` | T5.1–T5.3, T5.6 | Noreen | bucket, region | Config dumps | account ID masked |
| `t5_photo_proxy_check` | T5.4–T5.5 | Noreen | `APP_BASE_URL` | Header capture | IP masked |
| `t6_network_iam_boundary` | T6.1–T6.4 | Noreen | public host, SG/instance IDs | Probe result, AccessDenied text | IDs masked |

## Expected-behaviour oracle
Each check compares against the "Expected result" column in `t1-t6-test-cases.md`; the script spec adds no new expectations.

## Open questions / settled points
1. Request format is settled: `multipart/form-data` to `POST /submit`.
2. Whether Nour's/Jana's scripts already cover T5.1–T5.3 and T6.2–T6.4; avoid duplicating, reference their logs instead.
3. Boundary is settled: 5,242,880 bytes accepted, 5,242,881 returns 413 (T2.4, T2.5).
