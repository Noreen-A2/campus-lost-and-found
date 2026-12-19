#!/usr/bin/env bash
set -euo pipefail
# Purpose : create N synthetic marker reports (default 3) and record their IDs for T7/T8.
# Needs   : infra.env key APP_BASE_URL, curl. Writes tests/aws/tmp/marker_ids.txt (git-ignored,
#           IDs only, no edit codes).
# Usage   : bash tests/aws/t_seed_marker_data.sh [N] [--no-photo]
# Expected: N lines "[ok] seeded report id=<n>"; IDs appended to marker_ids.txt.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd curl; need_var APP_BASE_URL
N=3; PHOTO=yes
for a in "$@"; do case "$a" in --no-photo) PHOTO=no ;; ''|*[!0-9]*) echo "usage: $0 [N] [--no-photo]" >&2; exit 2 ;; *) N="$a" ;; esac; done
start_log t_seed_marker_data
make_image "$TMP_DIR/seed.jpg" 1024 jpeg
for i in $(seq 1 "$N"); do
  if [[ "$PHOTO" == yes ]]; then submit_report "MARKER $(date -u +%s)-$i" "$TMP_DIR/seed.jpg"; else submit_report "MARKER $(date -u +%s)-$i"; fi
  if [[ "$LAST_STATUS" == 201 && -n "$REPORT_ID" ]]; then echo "$REPORT_ID" >> "$TMP_DIR/marker_ids.txt"; ok "seeded report id=$REPORT_ID"; else err "seeding $i failed (HTTP $LAST_STATUS)"; fi
done
rm -f "$TMP_DIR/seed.jpg"
info "marker ids: $(tr '\n' ' ' < "$TMP_DIR/marker_ids.txt")"
finish
