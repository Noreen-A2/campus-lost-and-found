#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose: restore PostgreSQL from an explicit S3 dump or the newest valid project backup.
# Required infra.env: AWS_REGION, S3_BUCKET_NAME; optional S3_BACKUP_PREFIX, S3_BACKUP_KEY.
# Usage: bash scripts/aws/ops/db-restore-from-s3.sh [s3-key]
# Expected: app is stopped during restore, DB is restored, then app is restarted.
# Safety: never deletes S3 objects, versions, the bucket, or PostgreSQL data volume.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"
[[ -f "$CONFIG_FILE" ]] || { echo "[error] infra.env not found" >&2; exit 1; }
# shellcheck disable=SC1090
source "$CONFIG_FILE"
: "${AWS_REGION:=us-east-1}"
: "${S3_BUCKET_NAME:?Set S3_BUCKET_NAME in infra.env}"
: "${S3_BACKUP_PREFIX:=backups/}"
S3_BACKUP_PREFIX="${S3_BACKUP_PREFIX#/}"
[[ "$S3_BACKUP_PREFIX" == */ ]] || S3_BACKUP_PREFIX+="/"
[[ "$S3_BACKUP_PREFIX" == "backups/" ]] || { echo "[error] S3_BACKUP_PREFIX must be backups/" >&2; exit 1; }

for cmd in aws docker jq; do command -v "$cmd" >/dev/null 2>&1 || { echo "[error] $cmd is required" >&2; exit 1; }; done
cd "$REPO_ROOT"
docker compose config --services | grep -Fxq app || { echo "[error] compose service app not found" >&2; exit 1; }
docker compose config --services | grep -Fxq db || { echo "[error] compose service db not found" >&2; exit 1; }

BACKUP_KEY="${1:-${S3_BACKUP_KEY:-}}"
if [[ -z "$BACKUP_KEY" ]]; then
  echo "[step] finding latest backup under s3://$S3_BUCKET_NAME/$S3_BACKUP_PREFIX"
  OBJECTS="$(aws s3api list-objects-v2 --bucket "$S3_BUCKET_NAME" --prefix "$S3_BACKUP_PREFIX" --region "$AWS_REGION" --output json)"
  BACKUP_KEY="$(jq -r --arg prefix "$S3_BACKUP_PREFIX" '
    [.Contents[]? | select(.Key | test("^" + $prefix + "db-[0-9]{8}T[0-9]{6}Z\\.sql$"))]
    | sort_by(.LastModified) | last | .Key // empty
  ' <<< "$OBJECTS")"
fi
[[ "$BACKUP_KEY" == "$S3_BACKUP_PREFIX"db-????????T??????Z.sql ]] || { echo "[error] no valid backup found or invalid backup key: $BACKUP_KEY" >&2; exit 1; }
[[ "$BACKUP_KEY" != *".."* && "$BACKUP_KEY" != /* ]] || { echo "[error] unsafe S3 key" >&2; exit 1; }

echo "[step] verifying selected backup"
aws s3api head-object --bucket "$S3_BUCKET_NAME" --key "$BACKUP_KEY" --region "$AWS_REGION" >/dev/null
TMP_DIR="$(mktemp -d)"; chmod 700 "$TMP_DIR"; trap 'rm -rf "$TMP_DIR"' EXIT
DUMP_FILE="$TMP_DIR/restore.sql"
aws s3 cp "s3://$S3_BUCKET_NAME/$BACKUP_KEY" "$DUMP_FILE" --region "$AWS_REGION" >/dev/null
[[ -s "$DUMP_FILE" ]] || { echo "[error] downloaded backup is empty" >&2; exit 1; }
grep -q 'PostgreSQL database dump' "$DUMP_FILE" || { echo "[error] file is not a PostgreSQL plain SQL dump" >&2; exit 1; }

APP_WAS_RUNNING=false
if [[ "$(docker compose ps --status running --services app)" == "app" ]]; then APP_WAS_RUNNING=true; fi
RESTART_APP=false
restore_cleanup() {
  status=$?
  if [[ "$APP_WAS_RUNNING" == true ]]; then
    echo "[step] restarting app after restore"
    docker compose start app || { echo "[error] app restart failed; start it manually with docker compose start app" >&2; status=1; }
  fi
  rm -rf "$TMP_DIR"
  exit "$status"
}
trap restore_cleanup EXIT

echo "[step] stopping app to prevent requests during database restore"
docker compose stop app
echo "[step] checking database is ready"
docker compose exec -T db sh -c 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"' >/dev/null
echo "[step] restoring $BACKUP_KEY (S3 source remains untouched)"
docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1' < "$DUMP_FILE"
echo "[ok] database restore completed"
echo "S3_BACKUP_KEY=$BACKUP_KEY"
echo "[ok] original S3 backup and all object versions were left untouched"
