#!/usr/bin/env bash
set -Eeuo pipefail

# T8 (database recovery from the disk snapshot): start PostgreSQL 16 on the
# RESTORED data and prove the reports table is there and readable.
#
# Run ON THE INSTANCE (EC2, or the Azure VM for the bonus) as root, after
# mount-restored-ebs-volume.sh (or mount-restored-data-disk.sh) has mounted the
# restored copy read-only at /mnt/data-restore:
#
#   sudo bash verify-restored-postgres.sh
#   sudo EXPECT_REPORT_ID=3 MIN_REPORTS=3 bash verify-restored-postgres.sh
#
# The restored mount stays read-only: its postgres/ directory is COPIED to a
# scratch directory, and a throwaway postgres:16-alpine container (no network,
# no published port, 256 MB memory limit) is started on the copy. The snapshot
# of a running database is crash-consistent, so PostgreSQL performs crash
# recovery at start; the log lines proving it are printed. Everything the
# script creates is removed at the end. The live database is not touched.
#
# Settings (environment, optional):
#   RESTORE_MOUNT     default /mnt/data-restore
#   POSTGRES_USER     default lostfound_app   (as in .env.example)
#   POSTGRES_DB       default lostfound       (as in .env.example)
#   MIN_REPORTS       default 1   (fail if fewer rows are found)
#   EXPECT_REPORT_ID  optional    (fail if this report id is missing)
#   PG_IMAGE          default postgres:16-alpine
#   WORK_PARENT       default /var/tmp

RESTORE_MOUNT="${RESTORE_MOUNT:-/mnt/data-restore}"
POSTGRES_USER="${POSTGRES_USER:-lostfound_app}"
POSTGRES_DB="${POSTGRES_DB:-lostfound}"
MIN_REPORTS="${MIN_REPORTS:-1}"
EXPECT_REPORT_ID="${EXPECT_REPORT_ID:-}"
PG_IMAGE="${PG_IMAGE:-postgres:16-alpine}"
WORK_PARENT="${WORK_PARENT:-/var/tmp}"
CONTAINER="clf-restore-check-$$"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

[[ "$EUID" -eq 0 ]] || fail "Run with sudo (the data files belong to the postgres user)."
[[ "$MIN_REPORTS" =~ ^[0-9]+$ ]] || fail "MIN_REPORTS must be a number."
[[ -z "$EXPECT_REPORT_ID" || "$EXPECT_REPORT_ID" =~ ^[0-9]+$ ]] || fail "EXPECT_REPORT_ID must be a number."
[[ "$POSTGRES_USER" =~ ^[A-Za-z_][A-Za-z0-9_]*$ && "$POSTGRES_DB" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] ||
  fail "POSTGRES_USER / POSTGRES_DB contain unexpected characters."
command -v docker >/dev/null 2>&1 || fail "docker is not installed."
findmnt --mountpoint "$RESTORE_MOUNT" >/dev/null 2>&1 || fail "$RESTORE_MOUNT is not mounted. Run the mount-restored script first."

SOURCE_DIR="$RESTORE_MOUNT/postgres"
[[ -f "$SOURCE_DIR/PG_VERSION" ]] || fail "No PostgreSQL data directory at $SOURCE_DIR."
PG_MAJOR="$(tr -d '[:space:]' < "$SOURCE_DIR/PG_VERSION")"
[[ "$PG_MAJOR" == "16" ]] || fail "Restored data is PostgreSQL $PG_MAJOR, expected 16."

NEEDED_KB="$(du -sk "$SOURCE_DIR" | cut -f1)"
FREE_KB="$(df -Pk "$WORK_PARENT" | awk 'NR==2 {print $4}')"
(( FREE_KB > NEEDED_KB * 2 )) || fail "Not enough free space in $WORK_PARENT (need ~$((NEEDED_KB * 2)) KB, have $FREE_KB KB)."

WORK_DIR="$(mktemp -d "$WORK_PARENT/clf-restore-check-XXXXXX")"

cleanup() {
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
  # Only ever remove the directory this script created.
  if [[ "$WORK_DIR" == "$WORK_PARENT"/clf-restore-check-* && -d "$WORK_DIR" ]]; then
    rm -rf -- "$WORK_DIR"
  fi
}
trap cleanup EXIT

echo "== 1. Copy the restored data directory (the restored mount stays read-only) =="
cp -a "$SOURCE_DIR" "$WORK_DIR/data"
echo "Copied $(du -sh "$WORK_DIR/data" | cut -f1) from $SOURCE_DIR"

echo
echo "== 2. Start a throwaway PostgreSQL 16 on the copy (no network, no published port) =="
docker run -d \
  --name "$CONTAINER" \
  --network none \
  --memory 256m \
  -v "$WORK_DIR/data:/var/lib/postgresql/data" \
  "$PG_IMAGE" >/dev/null

READY="false"
for _ in $(seq 1 60); do
  if docker exec "$CONTAINER" pg_isready -q -U "$POSTGRES_USER" -d "$POSTGRES_DB" 2>/dev/null; then
    READY="true"
    break
  fi
  if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" != "true" ]]; then
    break
  fi
  sleep 1
done

echo "PostgreSQL log (recovery lines):"
docker logs "$CONTAINER" 2>&1 | grep -E 'not properly shut down|automatic recovery|redo (starts|done)|ready to accept connections|FATAL|PANIC' | sed 's/^/  /' || true

[[ "$READY" == "true" ]] || fail "PostgreSQL did not start on the restored data."
echo "PASS: PostgreSQL 16 started on the restored data."

psql_q() {
  docker exec "$CONTAINER" psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tA -c "$1"
}

echo
echo "== 3. Query the restored reports table =="
REPORT_COUNT="$(psql_q 'SELECT count(*) FROM reports;')" || fail "Could not query the reports table."
echo "Reports in the restored database: $REPORT_COUNT"
echo "Latest reports (id | type | status | created_at):"
psql_q 'SELECT id, report_type, status, created_at FROM reports ORDER BY id DESC LIMIT 5;' | sed 's/^/  /'

RESULT="PASS"
if (( REPORT_COUNT < MIN_REPORTS )); then
  echo "FAIL: expected at least $MIN_REPORTS report(s), found $REPORT_COUNT."
  RESULT="FAIL"
else
  echo "PASS: at least $MIN_REPORTS report(s) recovered."
fi

if [[ -n "$EXPECT_REPORT_ID" ]]; then
  if [[ "$(psql_q "SELECT count(*) FROM reports WHERE id = $EXPECT_REPORT_ID;")" == "1" ]]; then
    echo "PASS: report $EXPECT_REPORT_ID (created before the snapshot) is present."
  else
    echo "FAIL: report $EXPECT_REPORT_ID is missing from the restored database."
    RESULT="FAIL"
  fi
fi

echo
echo "RESULT: $RESULT. Temporary container and copy are removed now; $RESTORE_MOUNT is unchanged."
[[ "$RESULT" == "PASS" ]]
