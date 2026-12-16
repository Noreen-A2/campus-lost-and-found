# Shared technical configuration and integration requirements

**Owner:** Solution Architect (Noreen). This revision reflects CSE363 Full Project Plan v2 (16 Dec 2026) and must be reviewed/approved by Noreen before live provisioning because every area depends on this file.

This file is the **contract** between areas. If your work needs a value that differs from what is written here, open a PR that updates this file first.

---

## 1. Fixed platform values

| Item | Value | Used by |
|------|-------|---------|
| AWS region | `us-east-1` | All |
| Availability Zone | `us-east-1a` | Network, compute, EBS |
| VPC CIDR | `10.0.0.0/16` | Network |
| Public subnet CIDR | `10.0.1.0/24` (us-east-1a) | Network, compute |
| Private subnet CIDR | `10.0.2.0/24` (us-east-1a; created, no default IGW/NAT route) | Network |
| EC2 instance type | `t3.micro` (2 vCPU, 1 GiB RAM) | Compute |
| AMI | Ubuntu Server 24.04 LTS (x86_64), latest Canonical AMI in us-east-1 looked up at launch, not hard-coded | Compute, scripts |
| Root volume | 16 GB gp3, encrypted | Compute |
| Data volume | 5 GB gp3, encrypted, same AZ as EC2 | EBS |
| Data mount point | `/mnt/data` (ext4, mounted by UUID in `/etc/fstab` with `nofail`) | EBS, Docker |
| Database data directory | `/mnt/data/postgres` | EBS, Docker |
| Instance metadata | IMDSv2 required, `http-put-response-hop-limit = 2` | Compute, app |
| Instance profile | `LabInstanceProfile` (role `LabRole`) | IAM, compute, app |
| Elastic IP / NAT Gateway | **Not used** | Network, cost |

**AWS naming/tags (Plan v2):** use `clf-lab-<component>` names and tags `Project=campus-lost-and-found`, `Course=CSE363`, `Environment=lab`, `Component`, `Author`, `Operator=noreen`, `ManagedBy`, and `Teardown=true`.

## 2. Network and ports

| Flow | Port | Allowed? |
|------|------|----------|
| Internet → EC2 (HTTP) | TCP 80 | Allowed from `0.0.0.0/0` |
| Team → EC2 (SSH) | TCP 22 | Allowed **only** from team members' current public IP /32 (or use EC2 Instance Connect) |
| Internet → EC2 (PostgreSQL) | TCP 5432 | **Blocked**: not in security group and not published by Docker |
| Host port 80 → app container | 80 → 8000 | Published |
| app → db (Compose internal network) | 5432 | Internal bridge network only |
| EC2 → S3 | HTTPS 443 | Via IGW, or S3 gateway endpoint if instructor approves |

Boundary tests must prove the allowed rows work and the blocked rows fail. The private subnet is created as part of the v2 network baseline but is not used for the public EC2 app; it has no default route to an IGW or NAT Gateway.

## 3. Containers (Docker Compose)

| Service | Image base | Container port | Host port | User | Restart | Health check |
|---------|-----------|----------------|-----------|------|---------|--------------|
| `app` | `python:3.12-slim` (final choice documented in the base-image ADR) | 8000 | 80 | non-root (`appuser`, UID 10001) | `unless-stopped` | `GET /healthz` returns 200 |
| `db` | `postgres:16` (or `postgres:16-alpine`) | 5432 | **none** | `postgres` | `unless-stopped` | `pg_isready -U $POSTGRES_USER -d $POSTGRES_DB` |

- Compose file name: `compose.yaml` in the repository root.
- Networks: one internal bridge network named `backend`; only `app` publishes a port.
- `app` must `depends_on: db` with `condition: service_healthy`.
- Memory limits are required (total must fit 1 GiB RAM with the OS): suggested starting point `app` 256 MiB, `db` 384 MiB. Ali tunes and documents the final values.
- Volume: `${POSTGRES_DATA_DIR}:/var/lib/postgresql/data` (bind mount).

## 4. Environment variables

All variables are listed in [`.env.example`](../../.env.example). The app must read configuration **only** from environment variables.

| Variable | Example | Consumer | Notes |
|----------|---------|----------|-------|
| `ENV_NAME` | `dev-hana`, `shared` | scripts, naming | See naming convention |
| `APP_ENV` | `development` / `production` | app | |
| `LOG_LEVEL` | `info` | app | |
| `APP_PORT` | `8000` | app, Dockerfile | Container port |
| `HOST_HTTP_PORT` | `80` | compose | Host port |
| `WEB_CONCURRENCY` | `1` | app | Uvicorn workers |
| `APP_SECRET_KEY` | random | app | Never committed |
| `MAX_UPLOAD_BYTES` | `5242880` | app | 5 MB limit |
| `ALLOWED_IMAGE_TYPES` | `image/jpeg,image/png` | app | Checked by magic bytes, not only by extension/header |
| `POSTGRES_HOST` | `db` | app | Compose service name |
| `POSTGRES_PORT` | `5432` | app | |
| `POSTGRES_DB` | `lostfound` | app, db | |
| `POSTGRES_USER` | `lostfound_app` | app, db | |
| `POSTGRES_PASSWORD` | secret | app, db | Never committed |
| `POSTGRES_DATA_DIR` | `/mnt/data/postgres` | compose | Bind mount source |
| `AWS_REGION` / `AWS_DEFAULT_REGION` | `us-east-1` | app, scripts | |
| `S3_BUCKET_NAME` | `clf-lab-photos-123456789012` | app, scripts | From naming convention |
| `S3_PHOTO_PREFIX` | `reports/` | app | |
| `S3_BACKUP_PREFIX` | `backups/db/` | scripts | |
| `PRESIGNED_URL_TTL_SECONDS` | `300` | app/tests | Storage-test demo only |
| `AWS_PROFILE` | empty on EC2 | app (local only) | Never set access keys |

## 5. Application interface contract

| Method | Path | Purpose |
|--------|------|---------|
| `GET` | `/` | Home / search page (filters: `q`, `location`, `type`, `status`) |
| `GET` | `/reports/new` | Report form |
| `POST` | `/reports` | Create report (multipart form with optional photo) → shows report ID and edit code |
| `GET` | `/reports/{report_id}` | Report detail |
| `GET` | `/reports/{report_id}/photo` | Streams the photo from S3 through LabRole |
| `POST` | `/reports/{report_id}/photo` | Replace photo (requires edit code) → new S3 object version, same key |
| `POST` | `/reports/{report_id}/claim` | Mark as claimed (requires edit code) |
| `GET` | `/healthz` | Liveness: returns `{"status":"ok"}` and 200 |
| `GET` | `/readyz` | Readiness: checks DB connection (and optionally S3 `HeadBucket`) |

Error rules: invalid type or size returns **HTTP 400/413** with a user-friendly message; a wrong edit code returns **403**.

## 6. Data contract

### PostgreSQL table `reports` (initial schema, owned by the app; changes via PR)

| Column | Type | Notes |
|--------|------|-------|
| `id` | `UUID` primary key | Report ID shown to the user |
| `type` | `TEXT` check in (`lost`, `found`) | |
| `title` | `TEXT` not null | Short item name |
| `description` | `TEXT` | |
| `campus_location` | `TEXT` not null | From a fixed list of campus locations |
| `event_date` | `DATE` not null | Date lost/found |
| `contact_note` | `TEXT` null | Synthetic only |
| `photo_s3_key` | `TEXT` null | e.g. `reports/<id>/photo` |
| `photo_content_type` | `TEXT` null | `image/jpeg` or `image/png` |
| `status` | `TEXT` check in (`open`, `claimed`, `closed`) default `open` | |
| `edit_code_hash` | `TEXT` not null | Hash only, never plain text |
| `created_at` / `updated_at` | `TIMESTAMPTZ` | |

### S3 layout (bucket `clf-<env>-photos-<account-id>`)

| Prefix | Content | Notes |
|--------|---------|-------|
| `reports/<report_id>/photo` | Report photo | Replacing a photo overwrites the **same key** so versioning keeps history |
| `backups/db/<YYYYMMDDTHHMMSSZ>.dump` | `pg_dump -Fc` output | Uploaded by backup script |
| `test/` | Storage-test artifacts | Deleted at teardown |

Bucket settings (all required): Block Public Access (all four), versioning **enabled**, default encryption SSE-S3, bucket policy denying `aws:SecureTransport = false`, lifecycle rule expiring **noncurrent versions after 30 days**.

## 7. Integration hand-offs

| From | To | What is handed over |
|------|----|---------------------|
| Jana (network/compute) | Nour, Ali, Maryam | VPC/subnet/SG IDs, instance ID, how to get the current public IP |
| Nour (IAM/storage) | Hana, Ali, Maryam | Bucket name, confirmed LabRole permissions, `/mnt/data` mounted and owned correctly |
| Hana (app) | Ali | App entry point (`uvicorn ...:app`), `requirements.txt`, health endpoints, required env vars |
| Ali (Docker) | Jana, Maryam, Jowairya | `compose.yaml`, start/stop commands, image sizes and optimization results |
| Maryam (automation) | All | Scripts for restart, status, IP check, backup, teardown; cost tracker |
| All | Jowairya | Evidence for T1–T8, recovery tests, contribution notes |
| Noreen (architecture) | All | Diagram, workflow mapping, ADRs, updates to this file |

## 8. Verification test IDs

The proposal defines tests **T1–T8**; Jowairya owns the final list in [`tests/verification/`](../../tests/verification/). Every area must produce the evidence its tests need.
