# tests/

| Folder | Owner | Content |
|--------|-------|---------|
| `local/` | Hana | pytest suite against local PostgreSQL with `STORAGE_BACKEND=local` |
| `aws/` | Jowairya | Executable T1–T8 scripts and result tables, container-failure recovery, dual DB recovery |

## Verification tests (from the Full Project Plan §4.7)

| ID | Area | Checks | Run by |
|----|------|--------|--------|
| T1–T2 | Health & uploads | `GET /health` 200; synthetic lost/found creation; spoofed/non-image rejected (400); > 5 MB rejected (413) | Jowairya (public) |
| T3–T4 | Search, versioning & claim | Keyword/location/type filters; invalid edit code 403; same-key photo replacement creates new S3 version; close via edit code and `COORDINATOR_CODE` | Jowairya (public) + Noreen (S3 versions) |
| T5–T6 | Security & storage | Direct S3 public access blocked; app-proxied photo via LabRole; presigned URL test; external 5432 unreachable; `aws iam create-user` denied | Noreen (AWS-internal) |
| T7–T8 | Resilience & recovery | Container kill/restart with data persisted on EBS; DB recovery from EBS snapshot **and** S3 `pg_dump` | Noreen (AWS-internal) |

Results tables live here; raw logs/screenshots live in `docs/evidence/`.

## Safety: the app is deployed
The scripts in `aws/` **write data** to the app they target: they create synthetic reports and photos, T7 kills containers, T8 restores databases. Run them only against a test stack, or against the live site only when Noreen runs them on purpose. Results already recorded: `aws/test-result-tables.md`.
