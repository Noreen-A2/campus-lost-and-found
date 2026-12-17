# T7–T8 Recovery Test Plan (Issue #20)

**Status:** PENDING DEPLOYMENT · all tests **NOT RUN** · **Blocks:** #21, #23 · **Depends on:** #14, #9, #17
All AWS actions are executed by **Noreen** in her Learner Lab account. Evidence → `docs/evidence/aws/` (redacted). No recovery success is assumed.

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

### Path A – EBS snapshot
- **Preconditions:** encrypted 5 GB gp3 volume mounted at `/mnt/data`; snapshot made by Maryam's `ebs-snapshot.sh` (#16) or Nour's script (#8/#9); synthetic marker data (known report IDs/count) recorded *before* snapshot; additional post-snapshot record added to prove restore point.
- **Required resources:** snapshot ID (masked in evidence), replacement volume, EC2 in us-east-1a.
- **Required scripts:** Nour's snapshot/restore (#9, "with documented fallback"), Maryam's `ebs-snapshot.sh`.
- **Backup identification:** snapshot ID, creation time, tag `Project=campus-lost-and-found`.
- **Restore procedure (high level, to be taken from #9):** stop db → create volume from snapshot → attach/mount at `/mnt/data` → start db. Exact commands **UNVERIFIED**; do not improvise.
- **Integrity verification:** compare report count and marker IDs with the pre-snapshot record; post-snapshot record absent (proves point-in-time); `/health` 200; app lists reports.
- **Expected:** data equals snapshot state. **Failure:** mount fails, DB won't start, counts differ.
- **Evidence:** snapshot listing, volume attach, before/after counts, `/health`.
- **Timings:** start of restore → `/health` 200.
- **Safety:** use only synthetic data; confirm correct volume ID; never delete the original volume until verified; take a fresh snapshot first; Noreen only.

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
| Backup ID | — | — |
| Restore start / end | — | — |
| Duration | — | — |
| Rows before / after | — | — |
| Result | NOT RUN | NOT RUN |
