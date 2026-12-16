
#!/usr/bin/env bash
set -Eeuo pipefail

# Restore a new encrypted EBS volume from the saved project snapshot.
# This script does NOT detach, delete, format, or mount the original volume.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: infra.env not found at $CONFIG_FILE" >&2
    echo "Copy infra.env.example to infra.env and configure it first." >&2
    exit 1
fi

# Load local configuration.
set -a
# shellcheck disable=SC1090
source "$CONFIG_FILE"
set +a

AWS_REGION="${AWS_REGION:-us-east-1}"
AWS_AZ="${AWS_AZ:-us-east-1a}"
PROJECT="${PROJECT:-clf}"
ENV_NAME="${ENV_NAME:-lab}"
OWNER="${OWNER:-noreen}"
INSTANCE_ID="${INSTANCE_ID:-}"
DATA_SNAPSHOT_ID="${DATA_SNAPSHOT_ID:-}"

RESTORE_DEVICE_NAME="/dev/sdg"
TIMESTAMP="$(date -u +%Y%m%dT%H%M)"
RESTORE_VOLUME_NAME="${PROJECT}-${ENV_NAME}-ebs-data-restore-${TIMESTAMP}"
RESTORE_VOLUME_ID=""

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

# Report the restored volume ID if a command fails after volume creation.
on_error() {
    local exit_status=$?

    if [[ -n "$RESTORE_VOLUME_ID" ]]; then
        echo >&2
        echo "ERROR: Restore operation failed after volume creation." >&2
        echo "Restored volume ID: $RESTORE_VOLUME_ID" >&2
        echo "The volume was NOT automatically deleted." >&2
        echo "Inspect its state and attachment in the AWS Console before taking action." >&2
    fi

    exit "$exit_status"
}

trap on_error ERR

command -v aws >/dev/null 2>&1 || fail "AWS CLI is not installed."
command -v jq >/dev/null 2>&1 || fail "jq is required. Install it before running this script."

[[ -n "$INSTANCE_ID" ]] || fail "INSTANCE_ID is missing from infra.env."
[[ -n "$DATA_SNAPSHOT_ID" ]] || fail "DATA_SNAPSHOT_ID is missing from infra.env."

[[ "$INSTANCE_ID" =~ ^i-[0-9a-f]+$ ]] || fail "Invalid EC2 instance ID: $INSTANCE_ID"
[[ "$DATA_SNAPSHOT_ID" =~ ^snap-[0-9a-f]+$ ]] || fail "Invalid snapshot ID: $DATA_SNAPSHOT_ID"

echo "Checking target EC2 instance..."

INSTANCE_AZ="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' \
    --output text)"

[[ "$INSTANCE_AZ" == "$AWS_AZ" ]] || fail \
    "Instance AZ ($INSTANCE_AZ) does not match configured AWS_AZ ($AWS_AZ)."

echo "Checking whether $RESTORE_DEVICE_NAME is already in use..."

DEVICE_IN_USE="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query "Reservations[0].Instances[0].BlockDeviceMappings[?DeviceName=='$RESTORE_DEVICE_NAME'].DeviceName | [0]" \
    --output text)"

[[ "$DEVICE_IN_USE" == "None" ]] || fail \
    "Device name $RESTORE_DEVICE_NAME is already in use by this instance."

echo "Checking source snapshot..."

SNAPSHOT_INFO="$(aws ec2 describe-snapshots \
    --region "$AWS_REGION" \
    --snapshot-ids "$DATA_SNAPSHOT_ID" \
    --query 'Snapshots[0].[State,Encrypted,VolumeSize,Tags[?Key==`Project`]|[0].Value,Tags[?Key==`Name`]|[0].Value]' \
    --output json)"

SNAPSHOT_STATE="$(jq -r '.[0]' <<< "$SNAPSHOT_INFO")"
SNAPSHOT_ENCRYPTED="$(jq -r '.[1]' <<< "$SNAPSHOT_INFO")"
SNAPSHOT_SIZE="$(jq -r '.[2]' <<< "$SNAPSHOT_INFO")"
SNAPSHOT_PROJECT="$(jq -r '.[3]' <<< "$SNAPSHOT_INFO")"
SNAPSHOT_NAME="$(jq -r '.[4]' <<< "$SNAPSHOT_INFO")"

[[ "$SNAPSHOT_STATE" == "completed" ]] || fail \
    "Snapshot is not completed. Current state: $SNAPSHOT_STATE"

[[ "$SNAPSHOT_ENCRYPTED" == "true" ]] || fail \
    "Source snapshot is not encrypted. Refusing to restore it."

[[ "$SNAPSHOT_PROJECT" == "campus-lost-and-found" ]] || fail \
    "Snapshot Project tag does not match this project."

[[ "$SNAPSHOT_NAME" == "${PROJECT}-${ENV_NAME}-snap-data-"* ]] || fail \
    "Snapshot Name tag does not match the expected naming convention."

[[ "$SNAPSHOT_SIZE" =~ ^[0-9]+$ ]] || fail \
    "Could not determine snapshot volume size."

echo "Snapshot verified:"
echo "  Snapshot: $DATA_SNAPSHOT_ID"
echo "  Size:     ${SNAPSHOT_SIZE} GiB"
echo "  Encrypted: $SNAPSHOT_ENCRYPTED"
echo "  AZ:       $AWS_AZ"

echo
echo "Creating a separate restored EBS volume..."

RESTORE_VOLUME_ID="$(aws ec2 create-volume \
    --region "$AWS_REGION" \
    --availability-zone "$AWS_AZ" \
    --snapshot-id "$DATA_SNAPSHOT_ID" \
    --volume-type gp3 \
    --encrypted \
    --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=$RESTORE_VOLUME_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=storage},{Key=Author,Value=nourrashadd},{Key=Operator,Value=$OWNER},{Key=ManagedBy,Value=script:restore-ebs-snapshot.sh},{Key=Teardown,Value=true}]" \
    --query 'VolumeId' \
    --output text)"

[[ "$RESTORE_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]] || fail \
    "AWS did not return a valid restored volume ID."

echo "Created restored volume: $RESTORE_VOLUME_ID"
echo "Waiting for volume to become available..."

aws ec2 wait volume-available \
    --region "$AWS_REGION" \
    --volume-ids "$RESTORE_VOLUME_ID"

echo "Attaching restored volume as $RESTORE_DEVICE_NAME..."

aws ec2 attach-volume \
    --region "$AWS_REGION" \
    --volume-id "$RESTORE_VOLUME_ID" \
    --instance-id "$INSTANCE_ID" \
    --device "$RESTORE_DEVICE_NAME" \
    >/dev/null

aws ec2 wait volume-in-use \
    --region "$AWS_REGION" \
    --volume-ids "$RESTORE_VOLUME_ID"

echo "Verifying restored volume..."

RESTORE_INFO="$(aws ec2 describe-volumes \
    --region "$AWS_REGION" \
    --volume-ids "$RESTORE_VOLUME_ID" \
    --query 'Volumes[0].[State,Encrypted,AvailabilityZone,Attachments[0].InstanceId]' \
    --output json)"

RESTORE_STATE="$(jq -r '.[0]' <<< "$RESTORE_INFO")"
RESTORE_ENCRYPTED="$(jq -r '.[1]' <<< "$RESTORE_INFO")"
RESTORE_AZ="$(jq -r '.[2]' <<< "$RESTORE_INFO")"
ATTACHED_INSTANCE="$(jq -r '.[3]' <<< "$RESTORE_INFO")"

[[ "$RESTORE_STATE" == "in-use" ]] || fail \
    "Restored volume is not attached. State: $RESTORE_STATE"

[[ "$RESTORE_ENCRYPTED" == "true" ]] || fail \
    "Restored volume encryption verification failed."

[[ "$RESTORE_AZ" == "$AWS_AZ" ]] || fail \
    "Restored volume is in the wrong Availability Zone."

[[ "$ATTACHED_INSTANCE" == "$INSTANCE_ID" ]] || fail \
    "Restored volume is not attached to the expected instance."

# All restore and verification steps completed successfully.
trap - ERR

echo
echo "Restore volume created and attached successfully."
echo "  Snapshot:        $DATA_SNAPSHOT_ID"
echo "  Restored volume: $RESTORE_VOLUME_ID"
echo "  Device name:     $RESTORE_DEVICE_NAME"
echo "  Encrypted:       $RESTORE_ENCRYPTED"
echo
echo "IMPORTANT:"
echo "  The original volume was not modified."
echo "  This script did not format or mount the restored volume."
echo "  Do NOT run mount-ebs-volume.sh on this restored volume."
echo "  Verify it separately at /mnt/data-restore without formatting it."
echo
echo "Add this ID to your local infra.env (do not commit infra.env):"
echo "RESTORED_VOLUME_ID=$RESTORE_VOLUME_ID"
