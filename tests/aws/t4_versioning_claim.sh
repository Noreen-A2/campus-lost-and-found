#!/usr/bin/env bash
set -euo pipefail
# Purpose : T4.1 same-key photo replacement creates a new S3 version, T4.2 claim with edit code,
#           T4.3 claim with COORDINATOR_CODE, T4.4 wrong coordinator code -> 403.
# Needs   : infra.env keys APP_BASE_URL S3_BUCKET_NAME AWS_REGION; aws CLI (Noreen's LabRole session);
#           COORDINATOR_CODE in the ENVIRONMENT only (never in a file, never printed):
#             read -rs COORDINATOR_CODE && export COORDINATOR_CODE
# Usage   : bash tests/aws/t4_versioning_claim.sh
# Expected: version count +1 on the same key, 200/200/403. Run by Noreen (S3 CLI).
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_cmd aws; need_var APP_BASE_URL; need_var S3_BUCKET_NAME; need_var COORDINATOR_CODE
REGION="${AWS_REGION:-us-east-1}"
start_log t4_versioning_claim
S="$(date -u +%s)"
make_image "$TMP_DIR/v1.jpg" 1024 jpeg
make_image "$TMP_DIR/v2.png" 1024 png

count_versions() { aws s3api list-object-versions --region "$REGION" --bucket "$S3_BUCKET_NAME" --prefix "$1" --query "length(Versions[?Key=='$1'])" --output text; }
latest_version() { aws s3api list-object-versions --region "$REGION" --bucket "$S3_BUCKET_NAME" --prefix "$1" --query 'Versions[?IsLatest]|[0].VersionId' --output text; }

step "T4.1 create report with photo, list versions, replace photo, list again"
submit_report "T4.1 versioning $S" "$TMP_DIR/v1.jpg"
expect_eq "create status" "$LAST_STATUS" 201
KEY="reports/$REPORT_ID/photo"; ID="$REPORT_ID"; CODE="$EDIT_CODE"
BEFORE="$(count_versions "$KEY")"; LATEST_BEFORE="$(latest_version "$KEY")"
info "versions before: $BEFORE (key $KEY)"
expect_eq "replace photo (valid edit code)" "$(http_code -X POST -F "edit_code=$CODE" -F "photo=@$TMP_DIR/v2.png;type=image/png" "$APP_BASE_URL/reports/$ID/photo")" 200
AFTER="$(count_versions "$KEY")"; LATEST_AFTER="$(latest_version "$KEY")"
info "versions after: $AFTER"
expect_eq "T4.1 version count +1" "$AFTER" "$((BEFORE + 1))"
if [[ "$LATEST_BEFORE" != "$LATEST_AFTER" ]]; then ok "T4.1 latest version id changed (before ${LATEST_BEFORE:0:6}..., after ${LATEST_AFTER:0:6}...)"; else err "T4.1 latest version id unchanged"; fi

step "T4.2 claim with the report's edit code"
code="$(http_code -X POST -F "edit_code=$CODE" "$APP_BASE_URL/reports/$ID/claim")"
expect_eq "T4.2 status" "$code" 200
if grep -qE '"status": *"claimed"' "$TMP_DIR/last_body"; then ok "T4.2 status is claimed"; else err "T4.2 status not claimed"; fi

step "T4.3 claim with COORDINATOR_CODE"
submit_report "T4.3 coordinator $S" ""; ID3="$REPORT_ID"
code="$(http_code -X POST -F "edit_code=$COORDINATOR_CODE" "$APP_BASE_URL/reports/$ID3/claim")"
expect_eq "T4.3 status" "$code" 200
if grep -qE '"status": *"claimed"' "$TMP_DIR/last_body"; then ok "T4.3 status is claimed"; else err "T4.3 status not claimed"; fi

step "T4.4 wrong coordinator code"
submit_report "T4.4 wrong coord $S" ""; ID4="$REPORT_ID"
expect_eq "T4.4 status" "$(http_code -X POST -F "edit_code=NOTTHECODE99" "$APP_BASE_URL/reports/$ID4/claim")" 403
rm -f "$TMP_DIR/v1.jpg" "$TMP_DIR/v2.png"
info "reminder: run cleanup-s3-test-objects.sh only for reports/test/; these reports are real synthetic rows (teardown removes them)"
finish
