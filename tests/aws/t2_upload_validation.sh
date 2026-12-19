#!/usr/bin/env bash
set -euo pipefail
# Purpose : T2.1-T2.5 upload validation on POST /submit: valid image, spoofed file (400),
#           oversized (413), exact 5 MB boundary accepted, 5 MB + 1 byte rejected (413).
# Needs   : infra.env key APP_BASE_URL, curl, dd. Builds synthetic files in tests/aws/tmp/.
# Usage   : bash tests/aws/t2_upload_validation.sh
# Expected: T2.1 201, T2.2 400, T2.3 413, T2.4 201 (5,242,880 B), T2.5 413 (5,242,881 B).
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_cmd dd; need_var APP_BASE_URL
start_log t2_upload_validation
LIMIT=5242880
S="$(date -u +%s)"

step "T2.1 valid small JPEG accepted"
make_image "$TMP_DIR/ok.jpg" 2048 jpeg
submit_report "T2.1 valid jpeg $S" "$TMP_DIR/ok.jpg"
expect_eq "T2.1 status" "$LAST_STATUS" 201
if [[ -n "$REPORT_ID" ]]; then
  expect_eq "T2.1 photo served" "$(http_code "$APP_BASE_URL/reports/$REPORT_ID/photo")" 200
fi

step "T2.2 spoofed file (.jpg name, text bytes) rejected"
printf 'plain text pretending to be a jpg' > "$TMP_DIR/fake.jpg"
submit_report "T2.2 spoofed $S" "$TMP_DIR/fake.jpg"
expect_eq "T2.2 status" "$LAST_STATUS" 400

step "T2.3 oversized (6 MB) rejected"
make_image "$TMP_DIR/big.jpg" $((6 * 1024 * 1024)) jpeg
submit_report "T2.3 oversized $S" "$TMP_DIR/big.jpg"
expect_eq "T2.3 status" "$LAST_STATUS" 413

step "T2.4 exactly $LIMIT bytes accepted"
make_image "$TMP_DIR/exact.jpg" "$LIMIT" jpeg
submit_report "T2.4 exact 5MB $S" "$TMP_DIR/exact.jpg"
expect_eq "T2.4 status" "$LAST_STATUS" 201

step "T2.5 $((LIMIT + 1)) bytes rejected"
make_image "$TMP_DIR/over.jpg" $((LIMIT + 1)) jpeg
submit_report "T2.5 one byte over $S" "$TMP_DIR/over.jpg"
expect_eq "T2.5 status" "$LAST_STATUS" 413

rm -f "$TMP_DIR"/{ok,fake,big,exact,over}.jpg
finish
