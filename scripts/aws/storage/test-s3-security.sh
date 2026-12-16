#!/usr/bin/env bash
set -euo pipefail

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

if [[ -z "$BUCKET" ]]; then
    echo "ERROR: S3_BUCKET_NAME is not set in infra.env."
    exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed."
    exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl is not installed."
    exit 1
fi

TEST_KEY="reports/test/security-check.txt"
TEMP_DIR="$(mktemp -d)"
TEST_FILE="$TEMP_DIR/security-check.txt"

trap 'rm -rf "$TEMP_DIR"' EXIT

echo "Security test file" > "$TEST_FILE"

echo "Uploading test object..."
aws s3api put-object \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --region "$REGION" >/dev/null

echo "Checking anonymous access..."
ANON_STATUS=$(curl -sS --max-time 15 \
    -o /dev/null \
    -w "%{http_code}" \
    "https://${BUCKET}.s3.${REGION}.amazonaws.com/${TEST_KEY}" || true)

if [[ "$ANON_STATUS" == "403" ]]; then
    echo "PASS: Anonymous access is denied (HTTP 403)."
else
    echo "FAIL: Expected anonymous access to be denied. HTTP status: $ANON_STATUS"
    exit 1
fi

echo "Checking TLS-only bucket policy..."

HTTP_STATUS=$(curl -sS --max-time 15 \
    -o /dev/null \
    -w "%{http_code}" \
    "http://${BUCKET}.s3.${REGION}.amazonaws.com/${TEST_KEY}" || true)

if [[ "$HTTP_STATUS" == "403" ]]; then
    echo "PASS: Non-TLS request is denied (HTTP 403)."
else
    echo "FAIL: Expected non-TLS request to be denied. HTTP status: $HTTP_STATUS"
    exit 1
fi

echo "S3 security tests completed successfully."
