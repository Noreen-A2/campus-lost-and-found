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

TEST_KEY="reports/test/presigned-url-test.txt"
TEMP_DIR="$(mktemp -d)"
TEST_FILE="$TEMP_DIR/test.txt"
DOWNLOAD_FILE="$TEMP_DIR/downloaded.txt"

trap 'rm -rf "$TEMP_DIR"' EXIT

echo "Presigned URL test object" > "$TEST_FILE"

echo "Uploading test object..."
aws s3api put-object \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --region "$REGION" >/dev/null

echo "Generating a presigned URL (60 seconds)..."
PRESIGNED_URL=$(aws s3 presign "s3://$BUCKET/$TEST_KEY" \
    --expires-in 60 \
    --region "$REGION")

echo "Checking that the URL works before expiry..."
HTTP_STATUS=$(curl -sS --max-time 15 \
    -o "$DOWNLOAD_FILE" \
    -w "%{http_code}" \
    "$PRESIGNED_URL" || true)

if [[ "$HTTP_STATUS" != "200" ]]; then
    echo "FAIL: URL did not work before expiry. HTTP status: $HTTP_STATUS"
    exit 1
fi

echo "PASS: Presigned URL works before expiry."

echo "Waiting 65 seconds for the URL to expire..."
sleep 65

echo "Checking that the expired URL is rejected..."
HTTP_STATUS=$(curl -sS --max-time 15 \
    -o /dev/null \
    -w "%{http_code}" \
    "$PRESIGNED_URL" || true)

if [[ "$HTTP_STATUS" == "403" ]]; then
    echo "PASS: Expired presigned URL was rejected (HTTP 403)."
else
    echo "FAIL: Expected HTTP 403 after expiry, received: $HTTP_STATUS"
    exit 1
fi

echo "Presigned URL expiry test completed successfully."
