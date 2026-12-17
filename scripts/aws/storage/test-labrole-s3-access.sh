#!/usr/bin/env bash
set -euo pipefail

# Prove that the EC2 instance reaches the project bucket through LabRole
# (LabInstanceProfile + IMDSv2) with ZERO static AWS keys.
# Issue #7 acceptance criterion: "App reaches S3 with zero static keys".
#
# Run ON the EC2 instance (not on the operator laptop):
#   bash test-labrole-s3-access.sh clf-lab-photos-<account-id>
#   bash test-labrole-s3-access.sh clf-lab-photos-<account-id> --container
#
# --container repeats the S3 call from inside a throwaway Docker container,
# which only works when the IMDSv2 hop limit is 2 (what the app container needs).
#
# The script uploads and reads back one synthetic object under reports/test/.
# Output contains no credentials; the account ID is redacted.

REGION="${AWS_REGION:-us-east-1}"
EXPECTED_ROLE="${EXPECTED_ROLE:-LabRole}"
IMDS="http://169.254.169.254"

usage() {
    echo "Usage: bash $0 <bucket-name> [--container]" >&2
    exit 1
}

[[ $# -ge 1 && $# -le 2 ]] || usage
BUCKET="$1"
CHECK_CONTAINER="false"
if [[ $# -eq 2 ]]; then
    [[ "$2" == "--container" ]] || usage
    CHECK_CONTAINER="true"
fi

if [[ ! "$BUCKET" =~ ^clf-[a-z]+-photos-[0-9]{12}$ ]]; then
    echo "ERROR: '$BUCKET' does not match the project bucket pattern clf-<env>-photos-<account-id>." >&2
    exit 1
fi

for cmd in aws curl; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command '$cmd' is not installed." >&2
        exit 1
    }
done

redact() {
    sed -E 's/[0-9]{12}/<ACCOUNT_ID>/g'
}

FAILURES=0
pass() { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; FAILURES=$((FAILURES + 1)); }

echo "== 1. No static AWS keys on this host =="

if [[ -n "${AWS_ACCESS_KEY_ID:-}" || -n "${AWS_SECRET_ACCESS_KEY:-}" || -n "${AWS_SESSION_TOKEN:-}" ]]; then
    fail "AWS key environment variables are set in this shell."
else
    pass "No AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY / AWS_SESSION_TOKEN in the environment."
fi

FOUND_FILES=""
for file in "$HOME/.aws/credentials" /root/.aws/credentials; do
    if [[ -r "$file" ]] && grep -qiE 'aws_access_key_id|aws_secret_access_key' "$file"; then
        FOUND_FILES+=" $file"
    fi
done

if [[ -n "$FOUND_FILES" ]]; then
    fail "Static keys found in:$FOUND_FILES (remove them; the instance profile must be the only source)."
else
    pass "No ~/.aws/credentials file with static keys."
fi

echo
echo "== 2. IMDSv2 serves temporary role credentials =="

IMDS_TOKEN="$(curl -sS --max-time 5 -X PUT "$IMDS/latest/api/token" \
    -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)"

if [[ -z "$IMDS_TOKEN" ]]; then
    fail "Could not get an IMDSv2 token (is this an EC2 instance?)."
else
    pass "IMDSv2 token issued."

    V1_STATUS="$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' \
        "$IMDS/latest/meta-data/instance-id" || true)"
    if [[ "$V1_STATUS" == "401" ]]; then
        pass "IMDSv1 (no token) is rejected with HTTP 401, so IMDSv2 is required."
    else
        fail "IMDSv1 request returned HTTP $V1_STATUS; expected 401 (HttpTokens=required)."
    fi

    ROLE_NAME="$(curl -sS --max-time 5 -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" \
        "$IMDS/latest/meta-data/iam/security-credentials/" || true)"
    if [[ "$ROLE_NAME" == "$EXPECTED_ROLE" ]]; then
        pass "Instance profile exposes role '$ROLE_NAME'."
    else
        fail "Instance profile role is '${ROLE_NAME:-none}', expected '$EXPECTED_ROLE'."
    fi
fi

echo
echo "== 3. AWS CLI identity is the assumed LabRole =="

CALLER_ARN="$(aws sts get-caller-identity --region "$REGION" --query Arn --output text)"
echo "Caller: $(printf '%s' "$CALLER_ARN" | redact)"

if [[ "$CALLER_ARN" == *":assumed-role/$EXPECTED_ROLE/"* ]]; then
    pass "Requests are signed with temporary $EXPECTED_ROLE credentials."
else
    fail "Caller is not the assumed $EXPECTED_ROLE role."
fi

echo
echo "== 4. Put and get a synthetic object with the role credentials =="

TEST_KEY="reports/test/labrole-access-check.txt"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

printf 'LabRole access check %s\n' "$(date -u +%Y%m%dT%H%M%SZ)" > "$TEMP_DIR/upload.txt"

if aws s3api put-object --region "$REGION" --bucket "$BUCKET" --key "$TEST_KEY" \
    --body "$TEMP_DIR/upload.txt" --output text --query VersionId >/dev/null; then
    pass "PutObject to s3://$BUCKET/$TEST_KEY succeeded."
else
    fail "PutObject failed."
fi

if aws s3api get-object --region "$REGION" --bucket "$BUCKET" --key "$TEST_KEY" \
    "$TEMP_DIR/download.txt" >/dev/null && cmp -s "$TEMP_DIR/upload.txt" "$TEMP_DIR/download.txt"; then
    pass "GetObject returned the same content."
else
    fail "GetObject failed or returned different content."
fi

if [[ "$CHECK_CONTAINER" == "true" ]]; then
    echo
    echo "== 5. Same call from inside a container (needs IMDSv2 hop limit 2) =="

    if ! command -v docker >/dev/null 2>&1; then
        fail "docker is not installed; cannot run the container check."
    elif docker run --rm -e AWS_DEFAULT_REGION="$REGION" amazon/aws-cli \
        s3api head-object --bucket "$BUCKET" --key "$TEST_KEY" >/dev/null; then
        pass "A container with no keys reached S3 through the instance profile."
    else
        fail "Container could not reach S3. Check the instance metadata hop limit is 2."
    fi
fi

echo
if [[ "$FAILURES" -eq 0 ]]; then
    echo "RESULT: PASS. S3 is reached through $EXPECTED_ROLE with zero static keys."
    exit 0
fi

echo "RESULT: FAIL ($FAILURES check(s) failed)."
exit 1
