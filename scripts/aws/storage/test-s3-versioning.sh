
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

# Create a temporary test file.
echo "S3 versioning test - first upload" > "$TEST_FILE"

echo "Uploading the first version..."

FIRST_VERSION=$(aws s3api put-object \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --query VersionId \
    --output text)

echo "First version ID: $FIRST_VERSION"

# Change the file and upload it again using the same key.
echo "S3 versioning test - second upload" > "$TEST_FILE"

echo "Uploading the second version..."

SECOND_VERSION=$(aws s3api put-object \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --key "$TEST_KEY" \
    --body "$TEST_FILE" \
    --query VersionId \
    --output text)

echo "Second version ID: $SECOND_VERSION"

# List all versions of the test object.
echo "Checking stored versions..."

aws s3api list-object-versions \
    --region "$REGION" \
    --bucket "$BUCKET" \
    --prefix "$TEST_KEY" \
    --output table

# Verify that two distinct versions were created.
if [[ "$FIRST_VERSION" != "$SECOND_VERSION" ]] &&
   [[ "$FIRST_VERSION" != "None" ]] &&
   [[ "$SECOND_VERSION" != "None" ]]; then
    echo "PASS: Two different versions were created successfully."
else
    echo "FAIL: S3 versioning did not create two distinct versions."
    exit 1
fi
