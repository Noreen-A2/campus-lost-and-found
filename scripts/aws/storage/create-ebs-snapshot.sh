#!/usr/bin/env bash
set -Eeuo pipefail

# Create an encrypted snapshot of the project's EBS data volume.
# Run from the repository or any directory:
# bash scripts/aws/storage/create-ebs-snapshot.sh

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
: "${OWNER:=noreen}"
: "${DATA_VOLUME_ID:?Set DATA_VOLUME_ID in infra.env}"

command -v aws >/dev/null 2>&1 || {
  echo "ERROR: AWS CLI is not installed." >&2
  exit 1
}

if [[ ! "$DATA_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]]; then
  echo "ERROR: Invalid DATA_VOLUME_ID: $DATA_VOLUME_ID" >&2
  exit 1
fi

echo "Checking EBS volume: $DATA_VOLUME_ID"

# Backticks below are JMESPath literals, not shell expansions.
# shellcheck disable=SC2016
VOLUME_INFO="$(aws ec2 describe-volumes \
  --region "$AWS_REGION" \
  --volume-ids "$DATA_VOLUME_ID" \
  --query 'Volumes[0].[Encrypted,AvailabilityZone,State,Size,Tags[?Key==`Project`].Value | [0],Tags[?Key==`Name`].Value | [0]]' \
  --output text)"

read -r ENCRYPTED VOLUME_AZ VOLUME_STATE VOLUME_SIZE VOLUME_PROJECT VOLUME_NAME <<< "$VOLUME_INFO"

if [[ "$ENCRYPTED" != "True" ]]; then
  echo "ERROR: The EBS volume is not encrypted. Snapshot creation stopped." >&2
  exit 1
fi

if [[ "$VOLUME_AZ" != "$AWS_AZ" ]]; then
  echo "ERROR: Volume AZ is $VOLUME_AZ, expected $AWS_AZ." >&2
  exit 1
fi

if [[ "$VOLUME_STATE" != "in-use" && "$VOLUME_STATE" != "available" ]]; then
  echo "ERROR: Volume state is '$VOLUME_STATE'. Expected in-use or available." >&2
  exit 1
fi

if [[ "$VOLUME_PROJECT" != "campus-lost-and-found" ]]; then
  echo "ERROR: Volume Project tag does not match this project." >&2
  exit 1
fi

if [[ "$VOLUME_NAME" != "${PROJECT}-${ENV_NAME}-ebs-data" ]]; then
  echo "ERROR: Unexpected volume Name tag: $VOLUME_NAME" >&2
  exit 1
fi

echo "Volume checks passed."
echo "Encryption: $ENCRYPTED"
echo "Availability Zone: $VOLUME_AZ"
echo "State: $VOLUME_STATE"
echo "Size: ${VOLUME_SIZE} GiB"

TIMESTAMP="$(date -u +%Y%m%dT%H%M)"
SNAPSHOT_NAME="${PROJECT}-${ENV_NAME}-snap-data-${TIMESTAMP}"

echo
echo "Creating encrypted snapshot: $SNAPSHOT_NAME"

SNAPSHOT_ID="$(aws ec2 create-snapshot \
  --region "$AWS_REGION" \
  --volume-id "$DATA_VOLUME_ID" \
  --description "Encrypted data volume backup for campus-lost-and-found" \
  --tag-specifications "ResourceType=snapshot,Tags=[
    {Key=Name,Value=$SNAPSHOT_NAME},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=$ENV_NAME},
    {Key=Component,Value=backup},
    {Key=Author,Value=nourrashadd},
    {Key=Operator,Value=$OWNER},
    {Key=ManagedBy,Value=script:create-ebs-snapshot.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'SnapshotId' \
  --output text)"

echo "Snapshot created: $SNAPSHOT_ID"

echo
echo "Waiting for snapshot to complete..."
aws ec2 wait snapshot-completed \
  --region "$AWS_REGION" \
  --snapshot-ids "$SNAPSHOT_ID"

SNAPSHOT_ENCRYPTED="$(aws ec2 describe-snapshots \
  --region "$AWS_REGION" \
  --snapshot-ids "$SNAPSHOT_ID" \
  --query 'Snapshots[0].Encrypted' \
  --output text)"

if [[ "$SNAPSHOT_ENCRYPTED" != "True" ]]; then
  echo "ERROR: Snapshot encryption verification failed." >&2
  exit 1
fi

echo
echo "SUCCESS: Encrypted EBS snapshot created and completed."
echo "Source volume: $DATA_VOLUME_ID"
echo "Snapshot ID: $SNAPSHOT_ID"
echo "Snapshot name: $SNAPSHOT_NAME"
echo "Encrypted: $SNAPSHOT_ENCRYPTED"
echo
echo "Save this ID in your local infra.env (do NOT commit):"
echo "DATA_SNAPSHOT_ID=$SNAPSHOT_ID"
