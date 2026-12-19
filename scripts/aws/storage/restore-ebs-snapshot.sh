#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../../" && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

if [[ -f "$ENV_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$ENV_FILE"
else
    echo "ERROR: infra.env not found at $ENV_FILE" >&2
    exit 1
fi

AWS_REGION="${AWS_REGION:-us-east-1}"
AWS_AZ="${AWS_AZ:-us-east-1a}"
PROJECT="${PROJECT:-clf}"
ENV_NAME="${ENV_NAME:-lab}"
OWNER="${OWNER:-noreen}"
INSTANCE_ID="${INSTANCE_ID:-}"
DATA_SNAPSHOT_ID="${DATA_SNAPSHOT_ID:-}"

RESTORE_VOLUME_ID=""

fail() {
    echo "ERROR: $*" >&2

    if [[ "${RESTORE_VOLUME_ID:-}" =~ ^vol-[0-9a-f]+$ ]]; then
        echo >&2
        echo "Restore operation failed after volume creation." >&2
        echo "Restored volume ID: $RESTORE_VOLUME_ID" >&2
        echo "The volume was NOT automatically deleted." >&2
        echo "Inspect its state and attachment in the AWS Console before taking action." >&2
    fi

    exit 1
}

on_error() {
    local exit_code=$?
    echo "ERROR: Restore script failed at line ${BASH_LINENO[0]} (exit code: $exit_code)." >&2

    if [[ "${RESTORE_VOLUME_ID:-}" =~ ^vol-[0-9a-f]+$ ]]; then
        echo "Restored volume ID: $RESTORE_VOLUME_ID" >&2
        echo "The volume was NOT automatically deleted." >&2
    fi

    exit "$exit_code"
}

trap on_error ERR

command -v aws >/dev/null 2>&1 || fail "AWS CLI is required."
command -v jq >/dev/null 2>&1 || fail "jq is required."

[[ "$INSTANCE_ID" =~ ^i-[0-9a-f]+$ ]] || fail "Set a valid INSTANCE_ID in infra.env."
[[ "$DATA_SNAPSHOT_ID" =~ ^snap-[0-9a-f]+$ ]] || fail "Set a valid DATA_SNAPSHOT_ID in infra.env."

echo "Checking EC2 instance availability zone..."

INSTANCE_AZ="$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --region "$AWS_REGION" \
    --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' \
    --output text)"

[[ "$INSTANCE_AZ" == "$AWS_AZ" ]] || fail \
    "Instance AZ ($INSTANCE_AZ) does not match configured AZ ($AWS_AZ)."

echo "Checking whether /dev/sdg is available..."

ATTACHMENTS="$(aws ec2 describe-volumes \
    --filters "Name=attachment.instance-id,Values=$INSTANCE_ID" \
    --region "$AWS_REGION" \
    --output json)"

if echo "$ATTACHMENTS" | jq -e \
    '.Volumes[].Attachments[]? | select(.Device == "/dev/sdg")' >/dev/null; then
    fail "/dev/sdg is already in use by another volume."
fi

echo "Checking snapshot..."

SNAPSHOT_INFO="$(aws ec2 describe-snapshots \
    --snapshot-ids "$DATA_SNAPSHOT_ID" \
    --region "$AWS_REGION" \
    --output json)"

SNAPSHOT_STATE="$(echo "$SNAPSHOT_INFO" | jq -r '.Snapshots[0].State')"
SNAPSHOT_ENCRYPTED="$(echo "$SNAPSHOT_INFO" | jq -r '.Snapshots[0].Encrypted')"
SNAPSHOT_SIZE="$(echo "$SNAPSHOT_INFO" | jq -r '.Snapshots[0].VolumeSize')"
SNAPSHOT_PROJECT="$(echo "$SNAPSHOT_INFO" | jq -r \
    '.Snapshots[0].Tags[]? | select(.Key == "Project") | .Value')"
SNAPSHOT_NAME="$(echo "$SNAPSHOT_INFO" | jq -r \
    '.Snapshots[0].Tags[]? | select(.Key == "Name") | .Value')"

[[ "$SNAPSHOT_STATE" == "completed" ]] || fail \
    "Snapshot is not completed (state: $SNAPSHOT_STATE)."

[[ "$SNAPSHOT_ENCRYPTED" == "true" ]] || fail \
    "Snapshot is not encrypted."

[[ "$SNAPSHOT_PROJECT" == "campus-lost-and-found" ]] || fail \
    "Snapshot Project tag does not match this project."

[[ "$SNAPSHOT_NAME" == "clf-lab-snap-data-"* ]] || fail \
    "Snapshot Name tag does not match the expected naming convention."

[[ "$SNAPSHOT_SIZE" =~ ^[0-9]+$ ]] || fail \
    "Could not determine snapshot volume size."

echo "Creating a new encrypted volume from snapshot..."

RESTORE_VOLUME_ID="$(aws ec2 create-volume \
    --snapshot-id "$DATA_SNAPSHOT_ID" \
    --availability-zone "$AWS_AZ" \
    --volume-type gp3 \
    --encrypted \
    --tag-specifications "ResourceType=volume,Tags=[
        {Key=Name,Value=clf-${ENV_NAME}-ebs-restored},
        {Key=Project,Value=campus-lost-and-found},
        {Key=Course,Value=CSE363},
        {Key=Environment,Value=${ENV_NAME}},
        {Key=Component,Value=storage},
        {Key=Author,Value=nourrashadd},
        {Key=Operator,Value=${OWNER}},
        {Key=ManagedBy,Value=script:restore-ebs-snapshot.sh},
        {Key=Teardown,Value=true}
    ]" \
    --region "$AWS_REGION" \
    --query 'VolumeId' \
    --output text)"

[[ "$RESTORE_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]] || fail \
    "AWS did not return a valid restored volume ID."

echo "Created restored volume: $RESTORE_VOLUME_ID"

echo "Waiting for restored volume to become available..."

aws ec2 wait volume-available \
    --volume-ids "$RESTORE_VOLUME_ID" \
    --region "$AWS_REGION"

echo "Attaching restored volume..."

aws ec2 attach-volume \
    --volume-id "$RESTORE_VOLUME_ID" \
    --instance-id "$INSTANCE_ID" \
    --device /dev/sdg \
    --region "$AWS_REGION" >/dev/null

echo "Waiting for volume attachment..."

aws ec2 wait volume-in-use \
    --volume-ids "$RESTORE_VOLUME_ID" \
    --region "$AWS_REGION"

echo "Verifying restored volume..."

RESTORED_INFO="$(aws ec2 describe-volumes \
    --volume-ids "$RESTORE_VOLUME_ID" \
    --region "$AWS_REGION" \
    --output json)"

RESTORED_STATE="$(echo "$RESTORED_INFO" | jq -r '.Volumes[0].State')"
RESTORED_ENCRYPTED="$(echo "$RESTORED_INFO" | jq -r '.Volumes[0].Encrypted')"
RESTORED_AZ="$(echo "$RESTORED_INFO" | jq -r '.Volumes[0].AvailabilityZone')"
RESTORED_INSTANCE="$(echo "$RESTORED_INFO" | jq -r \
    '.Volumes[0].Attachments[0].InstanceId')"

[[ "$RESTORED_STATE" == "in-use" ]] || fail \
    "Restored volume is not in-use (state: $RESTORED_STATE)."

[[ "$RESTORED_ENCRYPTED" == "true" ]] || fail \
    "Restored volume is not encrypted."

[[ "$RESTORED_AZ" == "$AWS_AZ" ]] || fail \
    "Restored volume AZ does not match configured AZ."

[[ "$RESTORED_INSTANCE" == "$INSTANCE_ID" ]] || fail \
    "Restored volume is not attached to the expected instance."

echo
echo "=========================================="
echo "Snapshot restore completed successfully."
echo "=========================================="
echo "Snapshot ID:       $DATA_SNAPSHOT_ID"
echo "Restored Volume:   $RESTORE_VOLUME_ID"
echo "Instance ID:       $INSTANCE_ID"
echo "Availability Zone: $RESTORED_AZ"
echo "Device:            /dev/sdg"
echo "Encrypted:         $RESTORED_ENCRYPTED"
echo
echo "The original volume was NOT modified."
echo "The restored volume has NOT been formatted."
echo "Use mount-restored-ebs-volume.sh to inspect it read-only."
