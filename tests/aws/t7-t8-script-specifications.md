# T7–T8 Script Specifications (Issue #20)

**Status:** PENDING IMPLEMENTATION. Per issue #20, Jowairya writes and tests the recovery scripts locally and **Noreen executes them** in the Learner Lab; they go under `tests/aws/` (none are written in this pre-implementation package). Backup/restore operations scripts belong to Maryam (#17) and Nour (#9); Jowairya's T8 scripts must call those, not duplicate them.

## Rules
Same conventions as `t1-t6-script-specifications.md` (CONTRIBUTING.md §4, incl. `[step]/[ok]/[error]` logs and header comment): `#!/usr/bin/env bash`, `set -euo pipefail`, `infra.env`, timestamped logs, no secrets, `bash -n` + `shellcheck`, non-zero exit on failure. Runs on EC2 or Noreen's session only.

| Future script | Covers | Behaviour required | Must NOT do |
|---|---|---|---|
| `t7_container_failure` | T7 steps 1–13 | Log container states, kill app then db one at a time, poll `/health`, record ISO timestamps and durations, verify seeded report | Stop containers permanently; touch `/mnt/data` contents |
| `t8a_snapshot_recovery` | T8-A | Wrap Nour's runbook scripts in order (create snapshot → restore → `mount-restored-ebs-volume.sh` → `verify-restored-postgres.sh` with `EXPECT_REPORT_ID` → umount → `cleanup-restored-ebs-volume.sh --unmounted`); log `[step]/[ok]/[error]` and timings; record Blocked if AWS denies restore | Re-implement restore logic; mount anything at `/mnt/data`; reboot while the restored volume is attached |
| `t8b_s3_recovery` | T8-B | Call Maryam's `db-restore-from-s3.sh` (#17), then same integrity checks | Re-implement restore logic |
| `t_seed_marker_data` | Seeding | Create N synthetic reports, write IDs to a local untracked file | Use real names or photos |

Timing format: UTC ISO-8601; durations in seconds. Open question: container names in the final `compose.yaml` (ask Ali); the compose in the repo publishes `127.0.0.1:8000` only, while DEPLOYMENT.md has Noreen switch the app to port 80 in a separate `compose.aws.yaml` — tests must target the deployed host/port.
