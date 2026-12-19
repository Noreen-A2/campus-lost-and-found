#!/usr/bin/env bash
set -euo pipefail
# Purpose : T8-B recovery from an S3 pg_dump. Calls Maryam's db-restore-from-s3.sh exactly as committed
#           (#17), then checks integrity: reports table, row count, marker IDs, /health, app pages.
# Needs   : run ON EC2 from the compose directory. Preconditions: markers seeded
#           (t_seed_marker_data.sh) BEFORE the backup, db-backup-to-s3.sh already ran, and data loss
#           simulated in a way agreed with Noreen and Maryam (method UNVERIFIED; this script does not
#           simulate loss). Confirm with T8B_CONFIRM=YES.
#           Optional: RESTORE_SCRIPT (default scripts/aws/ops/db-restore-from-s3.sh), RESTORE_ARGS,
#           HEALTH_URL (default http://127.0.0.1/health), MARKER_IDS_FILE.
# Usage   : T8B_CONFIRM=YES bash tests/aws/t8b_s3_recovery.sh
# Expected: restore script exits 0, /health 200, every marker report readable, count >= markers.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd docker; need_cmd curl
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1/health}"; APP_BASE_URL="${HEALTH_URL%/health}"
RESTORE_SCRIPT="${RESTORE_SCRIPT:-$REPO_ROOT/scripts/aws/ops/db-restore-from-s3.sh}"
MARKERS="${MARKER_IDS_FILE:-$TMP_DIR/marker_ids.txt}"
COMPOSE_DIR="${COMPOSE_DIR:-$REPO_ROOT}"
start_log t8b_s3_recovery
[[ "${T8B_CONFIRM:-}" == YES ]] || { echo "[error] set T8B_CONFIRM=YES only after loss was simulated as agreed with Noreen/Maryam" >&2; exit 2; }
[[ -f "$RESTORE_SCRIPT" ]] || { echo "[error] $RESTORE_SCRIPT not found (Maryam's #17 not delivered)" >&2; exit 2; }
[[ -s "$MARKERS" ]] || { echo "[error] no marker IDs in $MARKERS (run t_seed_marker_data.sh before the backup)" >&2; exit 2; }
cd "$COMPOSE_DIR"
count() { docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tA -c "SELECT count(*) FROM reports"' 2>/dev/null | tr -d '[:space:]' || echo "n/a"; }
NMARK="$(wc -l < "$MARKERS" | tr -d ' ')"

step "state before restore"
info "rows before: $(count)"
T0="$(date +%s)"; info "restore start $(date -u +%Y-%m-%dT%H:%M:%SZ)"

step "run Maryam's restore script as committed"
# shellcheck disable=SC2086
if bash "$RESTORE_SCRIPT" ${RESTORE_ARGS:-}; then ok "restore script exit 0"; else err "restore script failed"; fi

step "wait for /health 200"
up=0; for _ in $(seq 1 120); do [[ "$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' "$HEALTH_URL" || true)" == 200 ]] && { up=1; break; }; sleep 2; done
DUR=$(( $(date +%s) - T0 ))
[[ $up -eq 1 ]] && ok "/health 200 after ${DUR}s (restore start -> health)" || err "/health did not return 200"

step "integrity checks"
reg="$(docker compose exec -T db sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tA -c "SELECT to_regclass('"'"'public.reports'"'"')"' 2>/dev/null | tr -d '[:space:]' || true)"
[[ "$reg" == reports ]] && ok "table reports exists (schema present)" || err "table reports missing"
AFTER="$(count)"; info "rows after: $AFTER"
if [[ "$AFTER" =~ ^[0-9]+$ ]] && (( AFTER >= NMARK )); then ok "row count $AFTER >= $NMARK markers"; else err "row count $AFTER < $NMARK markers"; fi
while read -r id; do
  [[ -n "$id" ]] || continue
  [[ "$(http_code "$APP_BASE_URL/reports/$id")" == 200 ]] && ok "marker report $id opens" || err "marker report $id missing"
done < "$MARKERS"
expect_eq "report list page" "$(http_code "$APP_BASE_URL/")" 200
finish
