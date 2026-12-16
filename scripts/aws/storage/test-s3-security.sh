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

# An anonymous http:// request is denied even without the TLS-only policy,
# so it proves nothing. Use the SAME signed (presigned) request over both
# schemes instead: SigV4 does not sign the scheme, so the only reason the
# http:// copy can fail is the aws:SecureTransport=false deny statement.
SIGNED_URL=$(aws s3 presign "s3://$BUCKET/$TEST_KEY" \
    --expires-in 120 \
    --region "$REGION")

HTTPS_STATUS=$(curl -sS --max-time 15 \
    -o /dev/null \
    -w "%{http_code}" \
    "$SIGNED_URL" || true)

if [[ "$HTTPS_STATUS" != "200" ]]; then
    echo "FAIL: Signed HTTPS request should succeed. HTTP status: $HTTPS_STATUS"
    exit 1
fi

echo "PASS: Signed HTTPS request is allowed (HTTP 200)."

INSECURE_URL="http://${SIGNED_URL#https://}"
INSECURE_BODY="$TEMP_DIR/insecure-response.xml"

HTTP_STATUS=$(curl -sS --max-time 15 \
    -o "$INSECURE_BODY" \
    -w "%{http_code}" \
    "$INSECURE_URL" || true)

if [[ "$HTTP_STATUS" == "403" ]] && grep -q "AccessDenied" "$INSECURE_BODY"; then
    echo "PASS: The same signed request over plain HTTP is denied (HTTP 403 AccessDenied)."
else
    echo "FAIL: Expected the signed HTTP request to be denied by the TLS-only policy."
    echo "HTTP status: $HTTP_STATUS"
    exit 1
fi

echo "S3 security tests completed successfully."
