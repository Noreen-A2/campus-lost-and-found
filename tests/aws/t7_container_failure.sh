#!/usr/bin/env bash
set -euo pipefail
# Purpose : T7 container failure and recovery: kill app, then db, one at a time; the restart policy
#           (unless-stopped) must bring both back with no manual `docker start`; data stays intact.
# Needs   : run ON the EC2 host (Noreen) from the compose project directory, docker access
#           (prefix with sudo if needed). Keys: APP_BASE_URL not required; HEALTH_URL defaults to
#           http://127.0.0.1/health (compose.yaml publishes host 80 -> app 8000).
#           COMPOSE_DIR (default: repo root). MARKER_IDS_FILE optional (see t_seed_marker_data.sh).
# Usage   : bash tests/aws/t7_container_failure.sh
# Expected: both containers healthy again unaided; /health 200; seeded report still readable;
#           timing table printed. Never stops containers permanently, never touches /mnt/data files.
# shellcheck source=lib.sh
# shellcheck disable=SC2034
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd docker; need_cmd curl
COMPOSE_DIR="${COMPOSE_DIR:-$REPO_ROOT}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1/health}"
BASE="${HEALTH_URL%/health}"
APP_BASE_URL="$BASE"  # used by lib.sh helpers (submit_report, http_code)
TIMEOUT="${RECOVERY_TIMEOUT:-180}"
start_log t7_container_failure
cd "$COMPOSE_DIR"
dc() { docker compose "$@"; }
iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }
cid() { dc ps -q "$1"; }
health_of() { docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$(cid "$1")"; }
restarts_of() { docker inspect -f '{{.RestartCount}}' "$(cid "$1")"; }
hcode() { curl -s --max-time 5 -o /dev/null -w '%{http_code}' "$HEALTH_URL" || true; }
# wait_200 -> sets WAITED (seconds)
wait_200() { local t0; t0="$(date +%s)"; while :; do [[ "$(hcode)" == 200 ]] && break; (( $(date +%s) - t0 > TIMEOUT )) && { WAITED=-1; return 1; }; sleep 1; done; WAITED=$(( $(date +%s) - t0 )); }
wait_healthy() { local t0; t0="$(date +%s)"; while [[ "$(health_of "$1")" != healthy ]]; do (( $(date +%s) - t0 > TIMEOUT )) && return 1; sleep 2; done; }

step "1. both containers healthy"
dc ps
for s in app db; do [[ "$(health_of $s)" == healthy ]] && ok "$s healthy" || err "$s not healthy before the test"; done
[[ "$FAILS" -eq 0 ]] || { finish || exit 1; }

step "2. baseline /health at $(iso)"
expect_eq "baseline /health" "$(hcode)" 200

step "3. create synthetic report (ID only is evidence)"
submit_report "T7 marker $(date -u +%s)"
expect_eq "create status" "$LAST_STATUS" 201
SEED_ID="$REPORT_ID"; info "seeded report id=$SEED_ID"

step "4. kill the APP container only"
R0="$(restarts_of app)"; APP_KILL_ISO="$(iso)"; APP_KILL_EPOCH="$(date +%s)"
sudo kill -9 "$(docker inspect -f '{{.State.Pid}}' "$(cid app)")"
info "app killed at $APP_KILL_ISO (RestartCount before: $R0)"

step "5-6. wait for automatic restart and /health 200"
if wait_200; then APP_REC=$(( $(date +%s) - APP_KILL_EPOCH )); ok "app healthy again in ${APP_REC}s (no manual start)"; else err "app did not recover in ${TIMEOUT}s"; APP_REC=-1; fi
APP_UP_ISO="$(iso)"
(( $(restarts_of app) > R0 )) && ok "RestartCount increased ($R0 -> $(restarts_of app)): restart policy did it" || err "RestartCount did not increase"

step "7. kill the DB container only"
R1="$(restarts_of db)"; DB_KILL_ISO="$(iso)"; DB_KILL_EPOCH="$(date +%s)"
sudo kill -9 "$(docker inspect -f '{{.State.Pid}}' "$(cid db)")"
info "db killed at $DB_KILL_ISO (RestartCount before: $R1)"
SEEN=""; for _ in $(seq 1 15); do SEEN="$SEEN $(hcode)"; sleep 1; done
info "/health codes during first 15 s:$SEEN"
if [[ "$SEEN" == *503* ]]; then ok "503 observed while db down (supports T1.2)"; else info "503 not observed (db restarted too fast or curl timed out); not a failure"; fi

step "8-10. wait for db restart, pg_isready, app<->db"
if wait_200; then DB_REC=$(( $(date +%s) - DB_KILL_EPOCH )); ok "/health 200 again ${DB_REC}s after db kill"; else err "stack did not recover after db kill"; DB_REC=-1; fi
DB_UP_ISO="$(iso)"
(( $(restarts_of db) > R1 )) && ok "db RestartCount increased" || err "db RestartCount did not increase"
wait_healthy db && ok "db healthy" || err "db not healthy"
dc exec -T db sh -c 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"' && ok "pg_isready OK" || err "pg_isready failed"
expect_eq "report page after recovery" "$(http_code "$BASE/reports/$SEED_ID")" 200

step "11. data location (read-only checks)"
SRC="$(docker inspect "$(cid db)" --format '{{range .Mounts}}{{.Source}}{{end}}')"
[[ "$SRC" == /mnt/data/postgres ]] && ok "db bind mount source is /mnt/data/postgres" || err "db mount source is '$SRC', expected /mnt/data/postgres"
findmnt --mountpoint /mnt/data >/dev/null 2>&1 && ok "/mnt/data is a mount point (EBS)" || err "/mnt/data is not mounted"
ls -ld /mnt/data/postgres

step "12. timings"
printf '| Metric | App | DB |\n|---|---|---|\n| Kill time | %s | %s |\n| Healthy again (observed) | %s | %s |\n| Recovery duration (s) | %s | %s |\n' "$APP_KILL_ISO" "$DB_KILL_ISO" "$APP_UP_ISO" "$DB_UP_ISO" "$APP_REC" "$DB_REC"
info "13. save this log (redacted automatically) to docs/evidence/aws/T7-container-recovery-<yyyymmdd>.txt"
finish
