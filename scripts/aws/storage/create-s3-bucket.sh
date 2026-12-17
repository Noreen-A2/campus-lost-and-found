#!/usr/bin/env bash
set -euo pipefail

# Create and securely configure the project S3 bucket.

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

REGION="${AWS_REGION:-us-east-1}"
PROJECT_NAME="${PROJECT:-clf}"
ENVIRONMENT="${ENV_NAME:-lab}"

# Get the current AWS account ID.
ACCOUNT_ID=$(aws sts get-caller-identity \
    --region "$REGION" \
    --query Account \
    --output text)

if [[ ! "$ACCOUNT_ID" =~ ^[0-9]{12}$ ]]; then
    echo "ERROR: Could not determine a valid AWS Account ID."
    exit 1
fi

EXPECTED_BUCKET="${PROJECT_NAME}-${ENVIRONMENT}-photos-${ACCOUNT_ID}"
BUCKET="${S3_BUCKET_NAME:-$EXPECTED_BUCKET}"

if [[ "$BUCKET" != "$EXPECTED_BUCKET" ]]; then
    echo "ERROR: S3_BUCKET_NAME does not match the expected project bucket."
    echo "Expected: $EXPECTED_BUCKET"
    echo "Found: $BUCKET"
    exit 1
fi

echo "AWS Account: $ACCOUNT_ID"
echo "Region: $REGION"
echo "Bucket: $BUCKET"

# Create the bucket if it does not already exist.
if aws s3api head-bucket \
    --bucket "$BUCKET" \
    --region "$REGION" 2>/dev/null; then
    echo "Bucket already exists and is accessible."
else
    echo "Creating S3 bucket..."

    if [[ "$REGION" == "us-east-1" ]]; then
        aws s3api create-bucket \
            --bucket "$BUCKET" \
            --region "$REGION"
    else
        aws s3api create-bucket \
            --bucket "$BUCKET" \
            --region "$REGION" \
            --create-bucket-configuration "LocationConstraint=$REGION"
    fi
fi

# Block all public access.
echo "Enabling S3 Block Public Access..."

aws s3api put-public-access-block \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# Enable bucket versioning.
echo "Enabling bucket versioning..."

aws s3api put-bucket-versioning \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --versioning-configuration Status=Enabled

# Enable server-side encryption using SSE-S3.
echo "Enabling SSE-S3 encryption..."

aws s3api put-bucket-encryption \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# Deny requests that do not use HTTPS.
echo "Applying HTTPS-only bucket policy..."

POLICY_FILE=$(mktemp)
trap 'rm -f "$POLICY_FILE"' EXIT

cat > "$POLICY_FILE" <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::$BUCKET",
        "arn:aws:s3:::$BUCKET/*"
      ],
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    }
  ]
}
EOF

aws s3api put-bucket-policy \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --policy "file://$POLICY_FILE"

# Expire noncurrent object versions after 30 days.
echo "Configuring lifecycle rule..."

aws s3api put-bucket-lifecycle-configuration \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --lifecycle-configuration \
    '{"Rules":[{"ID":"ExpireNoncurrentVersionsAfter30Days","Status":"Enabled","Filter":{"Prefix":""},"NoncurrentVersionExpiration":{"NoncurrentDays":30}}]}'

# Required project tags (docs/conventions/naming.md). Teardown and the final
# audit find resources by Project=campus-lost-and-found.
# put-bucket-tagging replaces the whole tag set, so re-running is safe.
echo "Applying project tags..."

aws s3api put-bucket-tagging \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --tagging "TagSet=[
        {Key=Name,Value=$BUCKET},
        {Key=Project,Value=campus-lost-and-found},
        {Key=Course,Value=CSE363},
        {Key=Environment,Value=$ENVIRONMENT},
        {Key=Component,Value=storage},
        {Key=Author,Value=nourrashadd},
        {Key=Operator,Value=${OWNER:-noreen}},
        {Key=ManagedBy,Value=script:create-s3-bucket.sh},
        {Key=Teardown,Value=true}
    ]"

TAGGED_PROJECT=$(aws s3api get-bucket-tagging \
    --bucket "$BUCKET" \
    --region "$REGION" \
    --query "TagSet[?Key=='Project'].Value | [0]" \
    --output text)

if [[ "$TAGGED_PROJECT" != "campus-lost-and-found" ]]; then
    echo "ERROR: Project tag was not applied to the bucket."
    exit 1
fi

echo
echo "SUCCESS: S3 bucket configured securely."
echo "Bucket: $BUCKET"
echo "Region: $REGION"
echo "Versioning: Enabled"
echo "Encryption: SSE-S3"
echo "Public Access: Blocked"
echo "HTTPS-only policy: Applied"
echo "Noncurrent versions expire after: 30 days"
echo "Tags: Project=campus-lost-and-found, Component=storage, ManagedBy=script:create-s3-bucket.sh, Teardown=true"

echo
echo "Add this value to infra.env:"
echo "S3_BUCKET_NAME=$BUCKET"
