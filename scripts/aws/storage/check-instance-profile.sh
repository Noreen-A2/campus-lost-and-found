#!/usr/bin/env bash

set -euo pipefail

# Verify that the EC2 instance has the expected IAM Instance Profile attached.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed."
    exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: infra.env was not found at $ENV_FILE"
    exit 1
fi

# Load project configuration.
set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

if [[ -z "${INSTANCE_ID:-}" ]]; then
    echo "ERROR: INSTANCE_ID is missing in infra.env."
    exit 1
fi

EXPECTED_PROFILE="${INSTANCE_PROFILE:-LabInstanceProfile}"
REGION="${AWS_REGION:-us-east-1}"

echo "Checking IAM Instance Profile attachment..."
echo "Instance ID: $INSTANCE_ID"
echo "Expected profile: $EXPECTED_PROFILE"
echo "AWS Region: $REGION"

ASSOCIATED_PROFILE_ARN=$(aws ec2 describe-iam-instance-profile-associations \
    --region "$REGION" \
    --filters "Name=instance-id,Values=$INSTANCE_ID" \
    --query "IamInstanceProfileAssociations[?State=='associated'].IamInstanceProfile.Arn" \
    --output text)

if [[ -z "$ASSOCIATED_PROFILE_ARN" || "$ASSOCIATED_PROFILE_ARN" == "None" ]]; then
    echo "FAIL: No associated IAM Instance Profile was found."
    exit 1
fi

if [[ "$ASSOCIATED_PROFILE_ARN" == */"$EXPECTED_PROFILE" ]]; then
    echo "PASS: The expected IAM Instance Profile is attached."
    echo "Profile ARN: $ASSOCIATED_PROFILE_ARN"
    exit 0
else
    echo "FAIL: The attached profile does not match the expected profile."
    echo "Attached profile ARN: $ASSOCIATED_PROFILE_ARN"
    echo "Expected profile: $EXPECTED_PROFILE"
    exit 1
fi
