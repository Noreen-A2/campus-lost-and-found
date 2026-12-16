
#!/usr/bin/env bash

set -u

# Test whether the current AWS identity is denied permission
# to create IAM users. This operation is not required by the app.

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed."
    exit 1
fi

TEST_USER="clf-iam-denied-test-$(date +%Y%m%d%H%M%S)"

echo "Testing whether iam:CreateUser is denied..."
echo "Test username: $TEST_USER"

if OUTPUT=$(aws iam create-user \
    --user-name "$TEST_USER" \
    --output json 2>&1); then

    echo "FAIL: iam:CreateUser was allowed unexpectedly."
    echo "Attempting to clean up the test user..."

    if aws iam delete-user --user-name "$TEST_USER"; then
        echo "Cleanup successful."
    else
        echo "WARNING: Cleanup failed. Tell the AWS Operator."
        echo "Test user: $TEST_USER"
    fi

    exit 1
else
    if [[ "$OUTPUT" == *"AccessDenied"* ]]; then
        echo "PASS: iam:CreateUser was denied as expected."
        echo "$OUTPUT"
        exit 0
    else
        echo "ERROR: The test failed for another reason:"
        echo "$OUTPUT"
        exit 2
    fi
fi
