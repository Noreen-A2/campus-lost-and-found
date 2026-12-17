#!/usr/bin/env bash
set -euo pipefail

# Test S3 bucket versioning by uploading the same key twice.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed."
    exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: infra.env was not found."
    exit 1
fi

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

REGION="${AWS_REGION:-us-east-1}"
BUCKET="${S3_BUCKET_NAME:-}"

if [[ -z "$BUCKET" ]]; then
    echo "ERROR: S3_BUCKET_NAME is missing in infra.env."
    exit 1
fi

TEST_KEY="reports/test/photo"
TEMP_DIR="$(mktemp -d)"
TEST_FILE="$TEMP_DIR/photo"

trap 'rm -rf "$TEMP_DIR"' EXIT

echo "First upload to s3://$BUCKET/$TEST_KEY"
echo "First version content" > "$TEST_FILE"

FIRST_VERSION=$(aws s3api put-object \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --query VersionId \
    --output text)

echo "Second upload to the same key..."
echo "Second version content" > "$TEST_FILE"

SECOND_VERSION=$(aws s3api put-object \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --query VersionId \
    --output text)

if [[ "$FIRST_VERSION" == "None" || "$SECOND_VERSION" == "None" ||
      "$FIRST_VERSION" == "$SECOND_VERSION" ]]; then
    echo "FAIL: Two distinct version IDs were not created."
    exit 1
fi

echo "Checking versions stored in S3..."

VERSION_COUNT=$(aws s3api list-object-versions \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --prefix "$TEST_KEY" \
    --query "length(Versions[?Key=='$TEST_KEY'])" \
    --output text)

echo "Versions found for test key: $VERSION_COUNT"

if [[ "$VERSION_COUNT" -ge 2 ]]; then
    echo "PASS: Two or more versions exist for the same key."
else
    echo "FAIL: Expected at least two versions, found $VERSION_COUNT."
    exit 1
fi

echo "PASS: S3 versioning test completed successfully."
