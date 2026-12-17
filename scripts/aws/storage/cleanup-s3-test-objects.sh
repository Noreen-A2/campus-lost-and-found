#!/usr/bin/env bash
set -euo pipefail

# Permanently remove the test objects the storage tests leave in the bucket:
# every version and delete marker under reports/test/ (written by
# test-s3-versioning.sh, test-presigned-url.sh, test-s3-security.sh and
# test-labrole-s3-access.sh). Real report photos live at reports/<numeric id>/photo
# and are never matched.
#
# Run AFTER the test output has been saved as evidence:
#   bash scripts/aws/storage/cleanup-s3-test-objects.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: infra.env not found."
    exit 1
fi

# shellcheck disable=SC1090
source "$ENV_FILE"

REGION="${AWS_REGION:-us-east-1}"
BUCKET="${S3_BUCKET_NAME:-}"
PREFIX="reports/test/"

if [[ -z "$BUCKET" ]]; then
    echo "ERROR: S3_BUCKET_NAME is not set in infra.env."
    exit 1
fi

if [[ ! "$BUCKET" =~ ^clf-[a-z]+-photos-[0-9]{12}$ ]]; then
    echo "ERROR: '$BUCKET' is not a project bucket (clf-<env>-photos-<account-id>)."
    exit 1
fi

for cmd in aws python3; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: $cmd is not installed."
        exit 1
    }
done

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

TOTAL=0
while true; do
    # Versions and delete markers, at most 1000 per call (the delete-objects limit).
    aws s3api list-object-versions \
        --region "$REGION" \
        --bucket "$BUCKET" \
        --prefix "$PREFIX" \
        --max-items 1000 \
        --output json > "$TEMP_DIR/versions.json"

    # Build the delete request; refuse anything outside the prefix.
    COUNT="$(python3 - "$TEMP_DIR/versions.json" "$TEMP_DIR/delete.json" "$PREFIX" <<'PY'
import json, sys
src, dst, prefix = sys.argv[1], sys.argv[2], sys.argv[3]
with open(src) as f:
    text = f.read().strip()
data = json.loads(text) if text else {}
objects = []
for entry in (data.get("Versions") or []) + (data.get("DeleteMarkers") or []):
    if not entry["Key"].startswith(prefix):
        sys.exit("unexpected key outside prefix: " + entry["Key"])
    objects.append({"Key": entry["Key"], "VersionId": entry["VersionId"]})
with open(dst, "w") as f:
    json.dump({"Objects": objects, "Quiet": True}, f)
print(len(objects))
PY
)"

    [[ "$COUNT" -gt 0 ]] || break

    echo "Deleting $COUNT object version(s) / delete marker(s) under s3://$BUCKET/$PREFIX ..."
    # Backticks are JMESPath literals, not shell expansions.
    # shellcheck disable=SC2016
    ERRORS="$(aws s3api delete-objects \
        --region "$REGION" \
        --bucket "$BUCKET" \
        --delete "file://$TEMP_DIR/delete.json" \
        --query 'length(Errors || `[]`)' \
        --output text)"

    if [[ "$ERRORS" != "0" ]]; then
        echo "ERROR: $ERRORS object(s) could not be deleted."
        exit 1
    fi

    TOTAL=$((TOTAL + COUNT))
done

# JMESPath has no arithmetic: fetch both counts and add them in the shell.
# shellcheck disable=SC2016
read -r REMAINING_VERSIONS REMAINING_MARKERS <<< "$(aws s3api list-object-versions \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --prefix "$PREFIX" \
    --query '[length(Versions || `[]`), length(DeleteMarkers || `[]`)]' \
    --output text)"
REMAINING=$((REMAINING_VERSIONS + REMAINING_MARKERS))

if [[ "$REMAINING" != "0" ]]; then
    echo "FAIL: $REMAINING version(s) still under $PREFIX."
    exit 1
fi

echo "SUCCESS: removed $TOTAL version(s)/marker(s); nothing left under s3://$BUCKET/$PREFIX"
echo "Objects outside $PREFIX were not touched."
