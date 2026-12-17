#!/usr/bin/env bash
set -euo pipefail

# Test whether the current AWS identity is denied permission
# to create IAM users. Sensitive account IDs are redacted in the output.

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed."
    exit 1
fi

TEST_USER="clf-iam-denied-test-$(date +%Y%m%d%H%M%S)"

echo "Testing whether iam:CreateUser is denied..."

if OUTPUT=$(aws iam create-user \
    --user-name "$TEST_USER" \
    --output json 2>&1); then

    echo "FAIL: iam:CreateUser was allowed unexpectedly."
    echo "Attempting to clean up the test user..."

    if aws iam delete-user --user-name "$TEST_USER" >/dev/null 2>&1; then
        echo "Cleanup successful."
    else
        echo "WARNING: Cleanup failed. The AWS Operator must investigate."
        echo "Test username: $TEST_USER"
    fi

    exit 1
else
    REDACTED_OUTPUT=$(printf '%s\n' "$OUTPUT" |
        sed -E 's/[0-9]{12}/<ACCOUNT_ID>/g')

    if [[ "$OUTPUT" == *"AccessDenied"* || "$OUTPUT" == *"AccessDeniedException"* ]]; then
        echo "PASS: iam:CreateUser was denied as expected."
        echo "Redacted AWS response:"
        echo "$REDACTED_OUTPUT"
        exit 0
    else
        echo "ERROR: The test failed for another reason:"
        echo "$REDACTED_OUTPUT"
        exit 2
    fi
fi
