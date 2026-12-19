#!/usr/bin/env bash
# Shared helpers for tests/aws/*.sh (sourced, not executed).
# Purpose : logging ([step]/[ok]/[error]), redaction, HTTP + synthetic-data helpers.
# Needs   : bash, curl. Optional untracked infra.env at the repo root (APP_BASE_URL, ...).
# Safety  : synthetic data only; edit codes are never printed (only masked); the whole
#           log stream is redacted (IPv4 addresses, 12-digit account IDs).

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$TESTS_DIR/../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$REPO_ROOT/infra.env"
  set +a
fi
LOG_DIR="$TESTS_DIR/logs"   # git-ignored (logs/)
TMP_DIR="$TESTS_DIR/tmp"    # git-ignored (tmp/)
mkdir -p "$LOG_DIR" "$TMP_DIR"
PASSES=0
FAILS=0
SKIPS=0

redact() { sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g; s/[0-9]{12}/<ACCOUNT_ID>/g'; }

# start_log <script-name>: tee everything (redacted) into logs/<name>-<UTC date>.log
start_log() {
  local name="$1"
  LOG_FILE="$LOG_DIR/${name}-$(date -u +%Y%m%dT%H%M%SZ).log"
  exec > >(redact | tee -a "$LOG_FILE") 2>&1
  echo "[step] $name started $(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
step() { echo "[step] $*"; }
ok()   { echo "[ok] $*"; PASSES=$((PASSES + 1)); }
err()  { echo "[error] $*" >&2; FAILS=$((FAILS + 1)); }
skip() { echo "[skip] $*"; SKIPS=$((SKIPS + 1)); }
info() { echo "[info] $*"; }

finish() {
  echo "[step] summary: ok=$PASSES error=$FAILS skipped=$SKIPS"
  sleep 0.3
  [[ "$FAILS" -eq 0 ]]
}

need_cmd() { command -v "$1" >/dev/null 2>&1 || { echo "[error] missing command: $1" >&2; exit 2; }; }
need_var() { [[ -n "${!1:-}" ]] || { echo "[error] set $1 (infra.env or environment)" >&2; exit 2; }; }

mask_code() { local c="$1"; printf '%s******' "${c:0:2}"; }

# expect_eq <label> <actual> <expected>
expect_eq() {
  if [[ "$2" == "$3" ]]; then ok "$1 (got $2)"; else err "$1: expected $3, got $2"; fi
}

# ---------- synthetic files ----------
# make_image <path> <size-bytes> [jpeg|png]: valid magic bytes, zero padding to exact size
make_image() {
  local path="$1" size="$2" kind="${3:-jpeg}"
  if [[ "$kind" == "png" ]]; then printf '\x89PNG\r\n\x1a\n' > "$path"; else printf '\xff\xd8\xff\xe0\x00\x10JFIF\x00' > "$path"; fi
  dd if=/dev/zero of="$path" bs=1 seek="$size" count=0 2>/dev/null
  [[ "$(wc -c < "$path" | tr -d ' ')" == "$size" ]] || { echo "[error] could not build $size-byte file" >&2; return 1; }
}

# ---------- HTTP helpers ----------
# http_code <curl args...>: prints the status code only; body goes to $TMP_DIR/last_body
http_code() {
  curl -sS --max-time "${CURL_TIMEOUT:-60}" -o "$TMP_DIR/last_body" -w '%{http_code}' "$@" || true
}

# submit_report <title> [photo-file] [type]: POST /submit (multipart/form-data)
# sets LAST_STATUS REPORT_ID EDIT_CODE (EDIT_CODE stays in memory, never printed)
submit_report() {
  local title="$1" photo="${2:-}" rtype="${3:-found}"
  local args=(-F "report_type=$rtype" -F "title=$title" -F "description=Synthetic test item"
              -F "campus_location=${LOCATION:-Test Hall}" -F "item_date=$(date -u +%F)" -F "contact_note=synthetic")
  if [[ -n "$photo" ]]; then
    local mime="image/jpeg"; [[ "$(head -c 4 "$photo" | od -An -tx1 | tr -d ' ')" == 89504e47 ]] && mime="image/png"
    args+=(-F "photo=@${photo};type=${mime}")
  fi
  LAST_STATUS="$(http_code "${args[@]}" "$APP_BASE_URL/submit")"
  REPORT_ID=""; EDIT_CODE=""
  if [[ "$LAST_STATUS" == "201" ]]; then
    REPORT_ID="$(grep -oE 'Report #[0-9]+ created' "$TMP_DIR/last_body" | grep -oE '[0-9]+' | head -1 || true)"
    EDIT_CODE="$(grep -oE '>[A-Z0-9]{8}<' "$TMP_DIR/last_body" | tr -d '<>' | head -1 || true)"
  fi
}

body_has() { grep -qF -- "$1" "$TMP_DIR/last_body"; }
