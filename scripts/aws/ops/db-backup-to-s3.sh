#!/usr/bin/env bash
set -Eeuo pipefail
# Purpose: create a PostgreSQL logical dump and upload it to the private S3 backup prefix.
# Required infra.env: AWS_REGION, S3_BUCKET_NAME; optional S3_BACKUP_PREFIX.
# Usage: bash scripts/aws/ops/db-backup-to-s3.sh. AWS execution is performed by Noreen.

SCRIPT_DIR="$(cd "$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"
[[ -f "$CONFIG_FILE" ]] || { echo "[error] infra.env not found; copy infra.env.example first" >&2; exit 1; }
# shellcheck disable=SC1090
source "$CONFIG_FILE"
: "\${AWS_REGION:=us-east-1}"
: "\${S3_BUCKET_NAME:?Set S3_BUCKET_NAME in infra.env}"
: "\${S3_BACKUP_PREFIX:=backups/}"
S3_BACKUP_PREFIX="\${S3_BACKUP_PREFIX#/}"
[[ "$S3_BACKUP_PREFIX" == */ ]] || S3_BACKUP_PREFIX+="/"
for cmd in aws docker; do command -v "$cmd" >/dev/null 2>&1 || { echo "[error] $cmd is required" >&2; exit 1; }; done
cd "$REPO_ROOT"
[[ -f compose.yaml ]] || { echo "[error] compose.yaml not found" >&2; exit 1; }
docker compose config --services | grep -Fxq db || { echo "[error] compose service db not found" >&2; exit 1; }

echo "[step] checking PostgreSQL and counting reports"
docker compose exec -T db sh -c 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"' >/dev/null
REPORT_COUNT="$(docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tA -v ON_ERROR_STOP=1 -c "SELECT count(*) FROM reports"' | tr -d '[:space:]')"
[[ "$REPORT_COUNT" =~ ^[0-9]+$ ]] || { echo "[error] could not read reports count" >&2; exit 1; }
TMP_DIR="$(mktemp -d)"; chmod 700 "$TMP_DIR"; trap 'rm -rf "$TMP_DIR"' EXIT
DUMP_FILE="$TMP_DIR/database.sql"
echo "[step] creating SQL dump"
docker compose exec -T db sh -c 'pg_dump --clean --if-exists --no-owner --no-privileges -U "$POSTGRES_USER" -d "$POSTGRES_DB"' > "$DUMP_FILE"
[[ -s "$DUMP_FILE" ]] || { echo "[error] dump is empty" >&2; exit 1; }

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
OBJECT_KEY="\${S3_BACKUP_PREFIX}db-\${TIMESTAMP}.sql"
echo "[step] uploading s3://\${S3_BUCKET_NAME}/\${OBJECT_KEY}"
aws s3 cp "$DUMP_FILE" "s3://\${S3_BUCKET_NAME}/\${OBJECT_KEY}" --region "$AWS_REGION" --sse AES256 --content-type text/plain --metadata "report-count=\${REPORT_COUNT},created-utc=\${TIMESTAMP}" >/dev/null
SIZE="$(aws s3api head-object --bucket "$S3_BUCKET_NAME" --key "$OBJECT_KEY" --region "$AWS_REGION" --query ContentLength --output text)"
SAVED_COUNT="$(aws s3api head-object --bucket "$S3_BUCKET_NAME" --key "$OBJECT_KEY" --region "$AWS_REGION" --query 'Metadata.report-count' --output text)"
VERSION_ID="$(aws s3api head-object --bucket "$S3_BUCKET_NAME" --key "$OBJECT_KEY" --region "$AWS_REGION" --query VersionId --output text)"
[[ "$SIZE" =~ ^[0-9]+$ && "$SIZE" -gt 0 && "$SAVED_COUNT" == "$REPORT_COUNT" ]] || { echo "[error] S3 object verification failed" >&2; exit 1; }
echo "[ok] backup uploaded and verified"
echo "S3_BACKUP_KEY=$OBJECT_KEY"
echo "S3_VERSION_ID=$VERSION_ID"
echo "REPORT_COUNT=$REPORT_COUNT"
echo "SIZE_BYTES=$SIZE"
