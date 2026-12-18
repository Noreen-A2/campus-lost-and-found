#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose:
# Create and verify an encrypted EBS snapshot of the project data volume.
#
# Required configuration:
# AWS_REGION, AWS_AZ, PROJECT, ENV_NAME, OWNER, DATA_VOLUME_ID
#
# Usage:
# bash scripts/aws/ops/ebs-snapshot.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "ERROR: infra.env not found. Copy infra.env.example to infra.env first." >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$CONFIG_FILE"

: "${AWS_REGION:=us-east-1}"
: "${AWS_AZ:=us-east-1a}"
: "${PROJECT:=clf}"
: "${ENV_NAME:=lab}"
: "${OWNER:?Set OWNER in infra.env}"
: "${DATA_VOLUME_ID:?Set DATA_VOLUME_ID in infra.env}"

AUTHOR="maryamsamehhh"
EXPECTED_VOLUME_SIZE=5

command -v aws >/dev/null 2>&1 || {
  echo "ERROR: AWS CLI is not installed." >&2
  exit 1
}

if [[ ! "$DATA_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]]; then
  echo "ERROR: Invalid DATA_VOLUME_ID." >&2
  exit 1
fi

echo "Checking EBS volume: $DATA_VOLUME_ID"

VOLUME_INFO="$(aws ec2 describe-volumes \
  --region "$AWS_REGION" \
  --volume-ids "$DATA_VOLUME_ID" \
  --query 'Volumes[0].[Encrypted,AvailabilityZone,State,Size,Tags[?Key==`Project`].Value | [0],Tags[?Key==`Name`].Value | [0]]' \
  --output text)"

read -r ENCRYPTED VOLUME_AZ VOLUME_STATE VOLUME_SIZE VOLUME_PROJECT VOLUME_NAME <<< "$VOLUME_INFO"

if [[ "$ENCRYPTED" != "True" ]]; then
  echo "ERROR: Source volume is not encrypted." >&2
  exit 1
fi

if [[ "$VOLUME_AZ" != "$AWS_AZ" ]]; then
  echo "ERROR: Volume AZ is $VOLUME_AZ, expected $AWS_AZ." >&2
  exit 1
fi

if [[ "$VOLUME_STATE" != "in-use" && "$VOLUME_STATE" != "available" ]]; then
  echo "ERROR: Unexpected volume state: $VOLUME_STATE" >&2
  exit 1
fi

if [[ "$VOLUME_SIZE" != "$EXPECTED_VOLUME_SIZE" ]]; then
  echo "ERROR: Expected ${EXPECTED_VOLUME_SIZE} GiB, found ${VOLUME_SIZE} GiB." >&2
  exit 1
fi

if [[ "$VOLUME_PROJECT" != "campus-lost-and-found" ]]; then
  echo "ERROR: Project tag mismatch." >&2
  exit 1
fi

if [[ "$VOLUME_NAME" != "${PROJECT}-${ENV_NAME}-ebs-data" ]]; then
  echo "ERROR: Unexpected volume Name tag: $VOLUME_NAME" >&2
  exit 1
fi

echo "Volume validation passed."

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
SNAPSHOT_NAME="${PROJECT}-${ENV_NAME}-snap-data-${TIMESTAMP}"

echo "Creating snapshot: $SNAPSHOT_NAME"

SNAPSHOT_ID="$(aws ec2 create-snapshot \
  --region "$AWS_REGION" \
  --volume-id "$DATA_VOLUME_ID" \
  --description "Encrypted data backup for campus-lost-and-found" \
  --tag-specifications "ResourceType=snapshot,Tags=[
    {Key=Name,Value=$SNAPSHOT_NAME},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=$ENV_NAME},
    {Key=Component,Value=backup},
    {Key=Author,Value=$AUTHOR},
    {Key=Operator,Value=$OWNER},
    {Key=ManagedBy,Value=script:ebs-snapshot.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'SnapshotId' \
  --output text)"

echo "Snapshot created: $SNAPSHOT_ID"
echo "Waiting for snapshot completion..."

aws ec2 wait snapshot-completed \
  --region "$AWS_REGION" \
  --snapshot-ids "$SNAPSHOT_ID"

SNAPSHOT_INFO="$(aws ec2 describe-snapshots \
  --region "$AWS_REGION" \
  --snapshot-ids "$SNAPSHOT_ID" \
  --query 'Snapshots[0].[State,Encrypted,VolumeId]' \
  --output text)"

read -r SNAPSHOT_STATE SNAPSHOT_ENCRYPTED SNAPSHOT_VOLUME <<< "$SNAPSHOT_INFO"

if [[ "$SNAPSHOT_STATE" != "completed" ||
      "$SNAPSHOT_ENCRYPTED" != "True" ||
      "$SNAPSHOT_VOLUME" != "$DATA_VOLUME_ID" ]]; then
  echo "ERROR: Snapshot verification failed." >&2
  exit 1
fi

echo
echo "SUCCESS: Encrypted EBS snapshot completed and verified."
echo "Source volume: $DATA_VOLUME_ID"
echo "Snapshot ID: $SNAPSHOT_ID"
echo "Snapshot name: $SNAPSHOT_NAME"
echo "Encrypted: $SNAPSHOT_ENCRYPTED"
echo
echo "Save this ID in local infra.env (do NOT commit):"
echo "DATA_SNAPSHOT_ID=$SNAPSHOT_ID"
