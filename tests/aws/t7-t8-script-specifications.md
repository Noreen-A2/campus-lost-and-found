# T7–T8 Script Specifications (Issue #20)

**Status:** IMPLEMENTED AND EXECUTED by Noreen in the Learner Lab. T7 kills the container process with `sudo kill -9 <PID>` because `docker kill` counts as a manual stop and `unless-stopped` would not restart it. Executed 2026-12-19 (results in `test-result-tables.md`, logs in `docs/evidence/aws/sync2-logs/`); UI regression 40/40 passed. Review by Noreen pending. Backup/restore operations scripts belong to Maryam (#17) and Nour (#9); Jowairya's T8 scripts must call those, not duplicate them.

## Rules
Same conventions as `t1-t6-script-specifications.md` (CONTRIBUTING.md §4, incl. `[step]/[ok]/[error]` logs and header comment): `#!/usr/bin/env bash`, `set -euo pipefail`, `infra.env`, timestamped logs, no secrets, `bash -n` + `shellcheck`, non-zero exit on failure. Runs on EC2 or Noreen's session only.

| Future script | Covers | Behaviour required | Must NOT do |
|---|---|---|---|
| `t7_container_failure` | T7 steps 1–13 | Log container states, kill app then db one at a time, poll `/health`, record ISO timestamps and durations, verify seeded report | Stop containers permanently; touch `/mnt/data` contents |
| `t8a_snapshot_recovery` | T8-A | Wrap Nour's runbook scripts in order (create snapshot → restore → `mount-restored-ebs-volume.sh` → `verify-restored-postgres.sh` with `EXPECT_REPORT_ID` → umount → `cleanup-restored-ebs-volume.sh --unmounted`); log `[step]/[ok]/[error]` and timings; record Blocked if AWS denies restore | Re-implement restore logic; mount anything at `/mnt/data`; reboot while the restored volume is attached |
| `t8b_s3_recovery` | T8-B | Call Maryam's `db-restore-from-s3.sh` (#17), then same integrity checks | Re-implement restore logic |
| `t_seed_marker_data` | Seeding | Create N synthetic reports, write IDs to a local untracked file | Use real names or photos |

Timing format: UTC ISO-8601; durations in seconds. Resolved from the final `compose.yaml` (Ali): app publishes `80:8000`, services are named `app` and `db`, bind mount from `POSTGRES_DATA_PATH`; no `compose.aws.yaml` is needed. Scripts use `docker compose` service names (not container names) and `HEALTH_URL` (default `http://127.0.0.1/health` on EC2). Still open: the method for simulating data loss before T8-B, and the argument list of Maryam's `db-restore-from-s3.sh` (use `RESTORE_ARGS`).
