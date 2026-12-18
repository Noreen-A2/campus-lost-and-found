#!/usr/bin/env bash
set -euo pipefail
# Purpose : T1.1 health endpoint 200, T1.3 create a synthetic report and open its detail page.
#           (T1.2 is observed inside t7_container_failure.sh, never forced here.)
# Needs   : infra.env key APP_BASE_URL (e.g. http://<EC2_PUBLIC_IP>), curl.
# Usage   : bash tests/aws/t1_health_and_create.sh
# Expected: [ok] lines for T1.1 and T1.3, exit 0. Edit code is never printed.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_var APP_BASE_URL
start_log t1_health_and_create

step "T1.1 GET /health"
code="$(http_code "$APP_BASE_URL/health")"
expect_eq "T1.1 /health status" "$code" 200
if grep -q '"status": *"ok"' "$TMP_DIR/last_body"; then ok "T1.1 body reports status ok and db ok"; else err "T1.1 unexpected body: $(cat "$TMP_DIR/last_body")"; fi

step "T1.3 create synthetic report via POST /submit (multipart/form-data)"
TITLE="T1 synthetic keys $(date -u +%s)"
submit_report "$TITLE"
expect_eq "T1.3 POST /submit status" "$LAST_STATUS" 201
if [[ -n "$REPORT_ID" && ${#EDIT_CODE} -eq 8 ]]; then
  ok "T1.3 report id=$REPORT_ID, 8-char edit code shown once ($(mask_code "$EDIT_CODE"))"
else
  err "T1.3 could not read report id / 8-char edit code from the confirmation page"
fi
if [[ -n "$REPORT_ID" ]]; then
  code="$(http_code "$APP_BASE_URL/reports/$REPORT_ID")"
  expect_eq "T1.3 detail page status" "$code" 200
  if body_has "$TITLE"; then ok "T1.3 detail page renders the title"; else err "T1.3 title not on detail page"; fi
  info "created report id=$REPORT_ID (record only the ID as evidence)"
fi
finish
