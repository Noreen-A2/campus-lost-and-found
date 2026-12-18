#!/usr/bin/env bash
set -euo pipefail
# Purpose : T5.1 Block Public Access, T5.2/T5.3 anonymous denial + TLS-only (via Nour's script),
#           T5.3 versioning / SSE-S3 / TLS policy / 30-day expiry config, T5.6 presigned URL expiry.
# Needs   : infra.env keys S3_BUCKET_NAME AWS_REGION; aws CLI in Noreen's LabRole session.
#           Reuses scripts/aws/storage/test-s3-security.sh and test-presigned-url.sh (not duplicated).
# Usage   : bash tests/aws/t5_s3_security.sh   (takes ~80 s because of the presigned expiry wait)
# Expected: all [ok]; bucket name/account ID masked in the log. Afterwards, once evidence is saved:
#           bash scripts/aws/storage/cleanup-s3-test-objects.sh
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd aws; need_var S3_BUCKET_NAME
REGION="${AWS_REGION:-us-east-1}"; B="$S3_BUCKET_NAME"
SD="$REPO_ROOT/scripts/aws/storage"
start_log t5_s3_security

step "T5.1 Block Public Access"
bpa="$(aws s3api get-public-access-block --region "$REGION" --bucket "$B" --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,IgnorePublicAcls,BlockPublicPolicy,RestrictPublicBuckets]' --output text | tr '\t' ' ')"
expect_eq "T5.1 four BPA settings" "$bpa" "True True True True"

step "T5.3 bucket hardening"
expect_eq "versioning" "$(aws s3api get-bucket-versioning --region "$REGION" --bucket "$B" --query Status --output text)" Enabled
expect_eq "SSE-S3" "$(aws s3api get-bucket-encryption --region "$REGION" --bucket "$B" --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)" AES256
POLICY="$(aws s3api get-bucket-policy --region "$REGION" --bucket "$B" --query Policy --output text)"
if grep -q 'aws:SecureTransport' <<< "$POLICY"; then ok "TLS-only policy present"; else err "TLS-only policy missing"; fi
expect_eq "noncurrent expiry days" "$(aws s3api get-bucket-lifecycle-configuration --region "$REGION" --bucket "$B" --query 'Rules[0].NoncurrentVersionExpiration.NoncurrentDays' --output text)" 30

step "T5.2 anonymous access denied + TLS-only (test-s3-security.sh)"
if bash "$SD/test-s3-security.sh"; then ok "test-s3-security.sh passed"; else err "test-s3-security.sh failed"; fi

step "T5.6 presigned URL works then expires (test-presigned-url.sh)"
if bash "$SD/test-presigned-url.sh"; then ok "test-presigned-url.sh passed"; else err "test-presigned-url.sh failed"; fi
finish
