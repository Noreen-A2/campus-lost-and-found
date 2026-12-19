#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose: restore PostgreSQL from an explicit S3 dump or the newest valid project backup.
# Required infra.env: AWS_REGION, S3_BUCKET_NAME; optional S3_BACKUP_PREFIX, S3_BACKUP_KEY.
# Usage: bash scripts/aws/ops/db-restore-from-s3.sh [s3-key]
# Expected: restore is transactional, report count matches S3 metadata, app starts and /health returns 200.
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

for cmd in aws docker jq curl; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "[error] $cmd is required" >&2; exit 1; }
done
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
[[ "$BACKUP_KEY" =~ ^backups/db-[0-9]{8}T[0-9]{6}Z\.sql$ ]] || {
  echo "[error] no valid backup found or invalid backup key: $BACKUP_KEY" >&2
  exit 1
}

echo "[step] verifying selected backup and report-count metadata"
HEAD="$(aws s3api head-object --bucket "$S3_BUCKET_NAME" --key "$BACKUP_KEY" --region "$AWS_REGION" --output json)"
EXPECTED_COUNT="$(jq -er '.Metadata["report-count"] // empty | select(test("^[0-9]+$"))' <<< "$HEAD")" || {
  echo "[error] backup is missing valid report-count metadata" >&2
  exit 1
}

TMP_DIR="$(mktemp -d)"
chmod 700 "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT
DUMP_FILE="$TMP_DIR/restore.sql"
aws s3 cp "s3://$S3_BUCKET_NAME/$BACKUP_KEY" "$DUMP_FILE" --region "$AWS_REGION" >/dev/null
[[ -s "$DUMP_FILE" ]] || { echo "[error] downloaded backup is empty" >&2; exit 1; }
grep -q 'PostgreSQL database dump' "$DUMP_FILE" || { echo "[error] file is not a PostgreSQL plain SQL dump" >&2; exit 1; }

APP_WAS_RUNNING=false
if [[ "$(docker compose ps --status running --services app)" == "app" ]]; then
  APP_WAS_RUNNING=true
fi

HEALTH_URL="${HEALTH_URL:-http://127.0.0.1/health}"
RESTORE_SUCCEEDED=false

wait_for_health() {
  echo "[step] waiting for /health to return 200"
  for _ in $(seq 1 60); do
    HTTP_STATUS="$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' "$HEALTH_URL" || true)"
    if [[ "$HTTP_STATUS" == "200" ]]; then
      echo "[ok] app health check returned 200"
      return 0
    fi
    sleep 2
  done
  echo "[error] app did not become healthy within 120 seconds" >&2
  return 1
}

restore_cleanup() {
  local status=$?
  if [[ "$RESTORE_SUCCEEDED" == true ]]; then
    echo "[step] starting app after successful restore"
    docker compose start app || status=1
    if [[ "$status" -eq 0 ]]; then
      wait_for_health || status=1
    fi
  elif [[ "$APP_WAS_RUNNING" == true ]]; then
    echo "[step] restoring original app running state after failed restore"
    docker compose start app || status=1
  fi
  rm -rf "$TMP_DIR"
  trap - EXIT
  exit "$status"
}
trap restore_cleanup EXIT

echo "[step] stopping app to prevent requests during database restore"
docker compose stop app

echo "[step] checking database is ready"
docker compose exec -T db sh -c 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"' >/dev/null

echo "[step] restoring $BACKUP_KEY in a single transaction"
docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 --single-transaction -f -' < "$DUMP_FILE"

echo "[step] verifying restored reports count"
ACTUAL_COUNT="$(docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tA -v ON_ERROR_STOP=1 -c "SELECT count(*) FROM reports"' | tr -d '[:space:]')"
[[ "$ACTUAL_COUNT" =~ ^[0-9]+$ && "$ACTUAL_COUNT" == "$EXPECTED_COUNT" ]] || {
  echo "[error] restored reports count ($ACTUAL_COUNT) does not match backup metadata ($EXPECTED_COUNT)" >&2
  exit 1
}

echo "[ok] restored reports count matches backup metadata: $ACTUAL_COUNT"
RESTORE_SUCCEEDED=true
echo "[ok] database restore completed"
echo "S3_BACKUP_KEY=$BACKUP_KEY"
echo "REPORT_COUNT=$ACTUAL_COUNT"
echo "[ok] original S3 backup and all object versions were left untouched"
