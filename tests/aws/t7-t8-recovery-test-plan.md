# T7–T8 Recovery Test Plan (Issue #20)

**Status:** EXECUTED 2026-12-19 (T7, T8-A, T8-B passed; see `test-result-tables.md`) · **Blocks:** #21, #23 · **Depends on:** #14, #9, #17
All AWS actions are executed by **Noreen** in her Learner Lab account. Evidence → `docs/evidence/aws/` (redacted). Recovery success is recorded only from the logs.

## T7 – Container failure and recovery
**Preconditions:** stack deployed; `restart: unless-stopped` configured for app and db (required by shared-configuration §3; confirm in delivered `compose.yaml`); `/health` 200; synthetic report seeded.

| Step | Action | Record |
|---|---|---|
| 1 | Verify both containers healthy | container status listing |
| 2 | Record app availability (`/health`) with timestamp | status, time |
| 3 | Create synthetic report; note ID | ID only (no edit code in evidence) |
| 4 | Kill the **app** container only | kill time |
| 5 | Observe automatic restart | time restart seen |
| 6 | Poll `/health` until 200 | recovery time (kill → 200) |
| 7 | Kill the **db** container separately | kill time |
| 8 | Observe automatic restart | time |
| 9 | Verify DB healthy (`pg_isready`) | time, output |
| 10 | Verify app↔DB connectivity (`/health` 200; report page loads) | status |
| 11 | Confirm seeded report still exists and data is under `/mnt/data/postgres` on EBS | listing of mount (redacted) |
| 12 | Compute recovery timings | table below |
| 13 | Save redacted evidence | file names per evidence plan |

**Acceptance (issue #20):** both containers return to healthy without manual intervention; data intact after both recovery methods. **Pass criteria (proposed):** both containers restart without manual `docker start`; `/health` returns 200; seeded report intact. **Fail:** container stays down, data missing, or manual intervention needed. Observe `/health` 503 while db is down (supports T1.2).

| Metric | App | DB |
|---|---|---|
| Kill time | — | — |
| Restart observed | — | — |
| Healthy again | — | — |
| Recovery duration | — | — |

## T8 – Dual database recovery

### Path A – EBS snapshot (follows `docs/deployment/ebs-storage-runbook.md`, issue #9)
Source of truth: Nour's merged runbook. Run by **Noreen**. Original `/mnt/data` and the live stack are never touched.
- **Preconditions:** encrypted 5 GB gp3 data volume mounted at `/mnt/data` with `/mnt/data/postgres`; synthetic reports created *before* the snapshot (note one report ID, used as `EXPECT_REPORT_ID`); `DATA_VOLUME_ID` in local `infra.env`.
- **Required scripts (all from Nour, #9):** `scripts/aws/storage/create-ebs-snapshot.sh` (then `DATA_SNAPSHOT_ID` in `infra.env`), `restore-ebs-snapshot.sh` (new encrypted gp3 volume attached as `/dev/sdg`; does not format or mount it), `mount-restored-ebs-volume.sh <vol-id>` (on EC2: mounts **read-only** at `/mnt/data-restore` with `ro,noload`), `verify-restored-postgres.sh`, `cleanup-restored-ebs-volume.sh`.
- **Procedure (runbook §5–7):**
  1. Snapshot; verify State `completed`, Encrypted `true`, size 5.
  2. Restore to a separate volume; verify `in-use`, encrypted, us-east-1a, attached to the instance.
  3. On EC2: `sudo bash mount-restored-ebs-volume.sh <vol-id>`; verify `findmnt /mnt/data-restore` shows `ro`.
  4. On EC2: `sudo EXPECT_REPORT_ID=<id> bash verify-restored-postgres.sh`. It copies `/mnt/data-restore/postgres`, starts a throwaway `postgres:16-alpine` (no network, no published port, 256 MB) and queries `reports`.
  5. `sudo umount /mnt/data-restore`, then `bash scripts/aws/storage/cleanup-restored-ebs-volume.sh --unmounted`; remove `RESTORED_VOLUME_ID` from `infra.env`.
- **Expected result:** the script prints crash-recovery log lines (`database system was not properly shut down; automatic recovery in progress`, then `ready to accept connections`; expected for a snapshot of a running DB), the report count, the `EXPECT_REPORT_ID` check, and ends `RESULT: PASS`. Live DB untouched.
- **Failure conditions:** read-only mount refused; Postgres does not start on the copy; count below `MIN_REPORTS` (default 1) or `EXPECT_REPORT_ID` missing; restored volume mounted anywhere but `/mnt/data-restore`.
- **Learner Lab may block restore:** if denied, do not retry repeatedly; keep original volume and snapshot; capture the exact error, command and time; mark **BLOCKED**, never PASS (runbook §8).
- **Evidence (runbook §9):** snapshot Completed/Encrypted; restored volume encrypted and attached; `/mnt/data-restore` mounted read-only with contents; `verify-restored-postgres.sh` output (recovery lines, count, `RESULT: PASS`); cleanup output. Redact account IDs and IPs.
- **Timings:** restore start → `RESULT: PASS`.
- **Safety:** synthetic data only; **never mount the restored volume at `/mnt/data`**: it is a block copy with the same filesystem UUID as the original; **do not reboot while the restored volume is attached** (the `UUID=` fstab entry could match either disk); delete the restored volume as soon as evidence is saved; keep the snapshot until Noreen confirms collection is complete; an EBS snapshot of a running DB is crash-consistent only (Path B covers a logical backup).

### Path B – S3 `pg_dump` backup
- **Preconditions:** `db-backup-to-s3.sh` (#17) produced `backups/db-<timestamp>.sql`; marker data recorded before backup.
- **Required resources:** S3 bucket (LabRole), running db container.
- **Required scripts:** `db-backup-to-s3.sh`, `db-restore-from-s3.sh` (Maryam, #17).
- **Backup identification:** object key `backups/db-<timestamp>.sql`, timestamp, version ID.
- **Restore procedure:** run the delivered restore script exactly as committed after simulating loss (method of simulating loss **UNVERIFIED**; agree with Noreen/Maryam, must be non-destructive to evidence).
- **Integrity verification:** report count, marker IDs, schema present (table `reports`), app lists and opens a report.
- **Expected:** data equals dump state. **Failure:** restore error, missing rows, schema mismatch.
- **Evidence:** S3 listing of dump (redacted), script log, before/after counts.
- **Timings:** restore start → `/health` 200.
- **Safety:** synthetic data; no dump contains real PII; mask bucket name's account suffix.

| Metric | Path A | Path B |
|---|---|---|
| Backup ID | masked in logs, see evidence | masked in logs, see evidence |
| Restore start / end | — | — |
| Duration | — | — |
| Rows before / after | — | — |
| Result | PASS (see `test-result-tables.md`) | PASS (see `test-result-tables.md`) |
