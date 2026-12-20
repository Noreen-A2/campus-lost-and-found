# tests/aws/ — T1–T8 verification scripts (issues #19, #20)

Owner: Jowairya. Executed 2026-12-19 (results: `test-result-tables.md`; logs: `docs/evidence/aws/sync2-logs/`).

> **Deployed app (https://clf-aiu.duckdns.org/): do not re-run these scripts casually.** They create synthetic reports and photos; T7 kills containers, T8 restores databases and EBS volumes. Re-running is for Noreen only, on purpose.
Conventions: CONTRIBUTING §4 (`set -euo pipefail`, `[step]/[ok]/[error]`, header comment). Logs are redacted (IPv4, 12-digit IDs) and written to `tests/aws/logs/` (git-ignored). Synthetic data only.

## One-time setup
Add to your untracked `infra.env`: `APP_BASE_URL=http://<EC2_PUBLIC_IP>` (new key, see `infra.env.example`). Other keys come from the existing file.
Windows: run in Git Bash or WSL (needs `bash`, `curl`, `dd`; `aws`, `nc` for Noreen's scripts).

## Scripts
| Script | Tests | Who runs it | Where |
|---|---|---|---|
| `t1_health_and_create.sh` | T1.1, T1.3 | Jowairya | laptop |
| `t2_upload_validation.sh` | T2.1–T2.5 | Jowairya | laptop |
| `t3_search_and_auth.sh` | T3.1–T3.3 | Jowairya | laptop |
| `t4_versioning_claim.sh` | T4.1–T4.4 | Noreen | needs AWS CLI + `COORDINATOR_CODE` in the environment |
| `t5_s3_security.sh` | T5.1–T5.3, T5.6 | Noreen | wraps Nour's `test-s3-security.sh`, `test-presigned-url.sh` |
| `t5_photo_proxy_check.sh` | T5.4, T5.5 | Noreen (on EC2 for the key check) | `ENV_FILE=<EC2 .env>` |
| `t6_network_iam_boundary.sh` | T6.1–T6.4 | Noreen (5432 probe from outside AWS) | wraps Nour's `test-denied-iam.sh`; Jana's `boundary-tests.sh` is run separately |
| `t_seed_marker_data.sh` | seeding | Noreen | before T7/T8 |
| `t7_container_failure.sh` | T7 (+ observes T1.2) | Noreen | on EC2 |
| `t8a_snapshot_recovery.sh <stage>` | T8-A | Noreen | stages: snapshot, restore (operator); verify (EC2, sudo -E); cleanup (operator) |
| `t8b_s3_recovery.sh` | T8-B | Noreen | on EC2, `T8B_CONFIRM=YES`, after Maryam's backup + agreed loss simulation |

## Order
Sync 2: seed → T1 → T2 → T3 → T4 → T5 → T6 → (before snapshot: seed marker data) → T8-A → T8-B → T7.
Save each log to `docs/evidence/aws/<test-id>-<short-name>-<yyyymmdd>.txt` and fill `test-result-tables.md` from the real output only.
Failures: open a bug with `defect-report-template.md`.
