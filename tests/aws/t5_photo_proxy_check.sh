#!/usr/bin/env bash
set -euo pipefail
# Purpose : T5.4 photo is proxied by the app with Cache-Control: no-store;
#           T5.5 app host holds no static AWS keys and an upload works through LabRole.
# Needs   : infra.env key APP_BASE_URL, curl. For the key check set ENV_FILE to the EC2 .env
#           (run this script ON the EC2 instance); on a laptop that part is skipped, not passed.
# Usage   : bash tests/aws/t5_photo_proxy_check.sh
#           ENV_FILE=/home/ubuntu/clf/.env bash tests/aws/t5_photo_proxy_check.sh      # on EC2
# Expected: image served, no-store header, no AWS key variable NAMES in .env, /health storage=s3.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_var APP_BASE_URL
start_log t5_photo_proxy_check
make_image "$TMP_DIR/p.jpg" 4096 jpeg

step "T5.5 /health reports the storage backend"
http_code "$APP_BASE_URL/health" >/dev/null
if grep -q '"storage": *"s3"' "$TMP_DIR/last_body"; then ok "storage backend is s3"; else err "storage backend is not s3 (body: $(cat "$TMP_DIR/last_body"))"; fi

step "T5.5 upload through LabRole"
submit_report "T5 proxy check $(date -u +%s)" "$TMP_DIR/p.jpg"
expect_eq "upload status" "$LAST_STATUS" 201

step "T5.4 proxied photo headers"
if [[ -n "$REPORT_ID" ]]; then
  curl -sS --max-time 30 -D "$TMP_DIR/headers" -o "$TMP_DIR/photo.out" "$APP_BASE_URL/reports/$REPORT_ID/photo" || true
  read -r first_line < "$TMP_DIR/headers" || true; [[ "$first_line" == *" 200"* ]] && ok "T5.4 photo status 200" || err "T5.4 photo status not 200"
  grep -qi '^cache-control: *no-store' "$TMP_DIR/headers" && ok "T5.4 Cache-Control: no-store present" || err "T5.4 no-store header missing"
  grep -qi '^content-type: *image/jpeg' "$TMP_DIR/headers" && ok "T5.4 content-type image/jpeg" || err "T5.4 content-type"
  if ! grep -qiE 'x-amz|amazonaws' "$TMP_DIR/headers"; then ok "T5.4 no S3 headers leak (served by the app)"; else err "T5.4 S3 headers visible"; fi
fi

step "T5.5 no static AWS keys in the app .env (variable names only)"
if [[ -n "${ENV_FILE:-}" && -f "$ENV_FILE" ]]; then
  names="$(grep -oE '^[A-Za-z_][A-Za-z0-9_]*' "$ENV_FILE" | sort -u || true)"
  if grep -qE '^AWS_(ACCESS_KEY_ID|SECRET_ACCESS_KEY|SESSION_TOKEN)$' <<< "$names"; then err "T5.5 static AWS key variable present"; else ok "T5.5 no AWS key variables (names listed below)"; echo "$names" | sed 's/^/  /'; fi
else
  skip "T5.5 key check needs ENV_FILE=<path to EC2 .env> (run on EC2). Not counted as a pass."
fi
rm -f "$TMP_DIR/p.jpg" "$TMP_DIR/photo.out"
finish
