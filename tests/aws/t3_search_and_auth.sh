#!/usr/bin/env bash
set -euo pipefail
# Purpose : T3.1 keyword search, T3.2 location/type/status filters (default open),
#           T3.3 wrong edit code -> 403 and report unchanged.
# Needs   : infra.env key APP_BASE_URL, curl. Creates 3 synthetic reports with a unique marker.
# Usage   : bash tests/aws/t3_search_and_auth.sh
# Expected: only matching reports are listed; wrong codes return 403. Edit codes masked.
# shellcheck source=lib.sh
# shellcheck disable=SC2034
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_var APP_BASE_URL
start_log t3_search_and_auth
M="T3M$(date -u +%s)"
make_image "$TMP_DIR/t3.jpg" 1024 jpeg

step "seed 3 synthetic reports (marker $M)"
LOCATION="Library T3";   submit_report "$M Alpha Bottle" "" found;  A_ID="$REPORT_ID"
LOCATION="Cafeteria T3"; submit_report "$M Beta Keys"   "" lost;    B_ID="$REPORT_ID"
LOCATION="Library T3";   submit_report "$M Gamma Umbrella" "" found; G_ID="$REPORT_ID"; G_CODE="$EDIT_CODE"
if [[ -z "$A_ID" || -z "$B_ID" || -z "$G_ID" ]]; then err "seeding failed"; finish || exit 1; fi
ok "seeded ids $A_ID $B_ID $G_ID"

# list <query args...>: fetch / with filters
list() { http_code -G "$@" "$APP_BASE_URL/" >/dev/null; }

step "T3.1 keyword search"
list --data-urlencode "q=$M Alpha Bottle"
if body_has "$M Alpha" && ! body_has "$M Beta" && ! body_has "$M Gamma"; then ok "T3.1 only the Bottle report listed"; else err "T3.1 wrong result set"; fi

step "T3.2 filters"
list --data-urlencode "q=$M" --data-urlencode "location=Cafeteria"
if body_has "$M Beta" && ! body_has "$M Alpha"; then ok "T3.2 location filter"; else err "T3.2 location filter"; fi
list --data-urlencode "q=$M" --data-urlencode "type=found"
if body_has "$M Alpha" && body_has "$M Gamma" && ! body_has "$M Beta"; then ok "T3.2 type filter"; else err "T3.2 type filter"; fi
list --data-urlencode "q=$M"
if body_has "$M Alpha" && body_has "$M Beta" && body_has "$M Gamma"; then ok "T3.2 default status shows open reports"; else err "T3.2 default status"; fi

step "T3.2 status filter (claim Gamma with its edit code first)"
expect_eq "claim Gamma" "$(http_code -X POST -F "edit_code=$G_CODE" "$APP_BASE_URL/reports/$G_ID/claim")" 200
list --data-urlencode "q=$M"
if ! body_has "$M Gamma" && body_has "$M Alpha"; then ok "T3.2 default (open) hides claimed"; else err "T3.2 default hides claimed"; fi
list --data-urlencode "q=$M" --data-urlencode "status=claimed"
if body_has "$M Gamma" && ! body_has "$M Alpha"; then ok "T3.2 status=claimed"; else err "T3.2 status=claimed"; fi
list --data-urlencode "q=$M" --data-urlencode "status=all"
if body_has "$M Gamma" && body_has "$M Alpha" && body_has "$M Beta"; then ok "T3.2 status=all"; else err "T3.2 status=all"; fi

step "T3.3 invalid edit code -> 403, report unchanged"
expect_eq "wrong code on claim" "$(http_code -X POST -F "edit_code=WRONG123" "$APP_BASE_URL/reports/$A_ID/claim")" 403
expect_eq "wrong code on photo replace" "$(http_code -X POST -F "edit_code=WRONG123" -F "photo=@$TMP_DIR/t3.jpg;type=image/jpeg" "$APP_BASE_URL/reports/$A_ID/photo")" 403
list --data-urlencode "q=$M Alpha"
if body_has "$M Alpha"; then ok "T3.3 report still open after rejected attempts"; else err "T3.3 report changed"; fi
rm -f "$TMP_DIR/t3.jpg"
finish
