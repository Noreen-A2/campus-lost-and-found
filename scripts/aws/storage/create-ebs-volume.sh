#!/usr/bin/env bash
set -Eeuo pipefail

# Create and attach the encrypted project EBS data volume.
# Run from the EC2 operator's configured AWS environment.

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
: "${DATA_VOLUME_GB:=5}"
: "${INSTANCE_ID:?Set INSTANCE_ID in infra.env}"
: "${PROJECT:=clf}"
: "${ENV_NAME:=lab}"
: "${OWNER:=noreen}"

command -v aws >/dev/null 2>&1 || {
  echo "ERROR: AWS CLI is not installed." >&2
  exit 1
}

INSTANCE_AZ="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' \
  --output text)"

if [[ "$INSTANCE_AZ" != "$AWS_AZ" ]]; then
  echo "ERROR: EC2 instance is in $INSTANCE_AZ, but data volume must be in $AWS_AZ." >&2
  exit 1
fi

VOLUME_NAME="${PROJECT}-${ENV_NAME}-ebs-data"
NEEDS_ATTACH="true"

if [[ -n "${DATA_VOLUME_ID:-}" ]]; then
  # Re-run: reuse the volume already recorded in infra.env instead of
  # creating (and paying for) a second data volume.
  if [[ ! "$DATA_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]]; then
    echo "ERROR: Invalid DATA_VOLUME_ID in infra.env: $DATA_VOLUME_ID" >&2
    exit 1
  fi

  echo "DATA_VOLUME_ID is set; checking existing volume $DATA_VOLUME_ID..."

  # Backticks below are JMESPath literals, not shell expansions.
  # shellcheck disable=SC2016
  if ! EXISTING_INFO="$(aws ec2 describe-volumes \
    --region "$AWS_REGION" \
    --volume-ids "$DATA_VOLUME_ID" \
    --query 'Volumes[0].[State,Encrypted,AvailabilityZone,Attachments[0].InstanceId,Tags[?Key==`Name`].Value | [0]]' \
    --output text 2>&1)"; then
    echo "ERROR: DATA_VOLUME_ID $DATA_VOLUME_ID could not be described:" >&2
    echo "$EXISTING_INFO" >&2
    echo "If the volume was deleted, clear DATA_VOLUME_ID in infra.env and run again." >&2
    exit 1
  fi

  read -r EX_STATE EX_ENCRYPTED EX_AZ EX_INSTANCE EX_NAME <<< "$EXISTING_INFO"

  if [[ "$EX_NAME" != "$VOLUME_NAME" || "$EX_ENCRYPTED" != "True" || "$EX_AZ" != "$AWS_AZ" ]]; then
    echo "ERROR: $DATA_VOLUME_ID is not the project data volume" >&2
    echo "(Name=$EX_NAME, Encrypted=$EX_ENCRYPTED, AZ=$EX_AZ; expected $VOLUME_NAME, True, $AWS_AZ)." >&2
    exit 1
  fi

  case "$EX_STATE" in
    in-use)
      if [[ "$EX_INSTANCE" != "$INSTANCE_ID" ]]; then
        echo "ERROR: $DATA_VOLUME_ID is attached to $EX_INSTANCE, not $INSTANCE_ID." >&2
        exit 1
      fi
      echo "Reusing $DATA_VOLUME_ID: already attached to $INSTANCE_ID."
      NEEDS_ATTACH="false"
      ;;
    available)
      echo "Reusing $DATA_VOLUME_ID: available, will attach it."
      ;;
    *)
      echo "ERROR: $DATA_VOLUME_ID is in state '$EX_STATE'. Wait or investigate before re-running." >&2
      exit 1
      ;;
  esac

  VOLUME_ID="$DATA_VOLUME_ID"
else
  # First run: refuse to create a duplicate if a project data volume exists.
  DUPLICATES="$(aws ec2 describe-volumes \
    --region "$AWS_REGION" \
    --filters "Name=tag:Name,Values=$VOLUME_NAME" "Name=tag:Project,Values=campus-lost-and-found" \
      "Name=status,Values=creating,available,in-use" \
    --query 'Volumes[].VolumeId' \
    --output text)"

  if [[ -n "$DUPLICATES" && "$DUPLICATES" != "None" ]]; then
    echo "ERROR: A project data volume already exists: $DUPLICATES" >&2
    echo "Set DATA_VOLUME_ID=<that id> in infra.env to reuse it." >&2
    exit 1
  fi

echo "Creating encrypted ${DATA_VOLUME_GB} GiB gp3 volume in ${AWS_AZ}..."

VOLUME_ID="$(aws ec2 create-volume \
  --region "$AWS_REGION" \
  --availability-zone "$AWS_AZ" \
  --size "$DATA_VOLUME_GB" \
  --volume-type gp3 \
  --encrypted \
  --tag-specifications "ResourceType=volume,Tags=[
    {Key=Name,Value=$VOLUME_NAME},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=$ENV_NAME},
    {Key=Component,Value=storage},
    {Key=Author,Value=nourrashadd},
    {Key=Operator,Value=$OWNER},
    {Key=ManagedBy,Value=script:create-ebs-volume.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'VolumeId' \
  --output text)"

echo "Created volume: $VOLUME_ID"
fi

if [[ "$NEEDS_ATTACH" == "true" ]]; then
echo "Waiting for volume to become available..."
aws ec2 wait volume-available \
  --region "$AWS_REGION" \
  --volume-ids "$VOLUME_ID"

echo "Attaching volume to $INSTANCE_ID..."
aws ec2 attach-volume \
  --region "$AWS_REGION" \
  --volume-id "$VOLUME_ID" \
  --instance-id "$INSTANCE_ID" \
  --device /dev/sdf

echo "Waiting for volume attachment..."
aws ec2 wait volume-in-use \
  --region "$AWS_REGION" \
  --volume-ids "$VOLUME_ID"
fi

echo
echo "SUCCESS: Data volume is attached."
echo "Volume ID: $VOLUME_ID"
echo "Add this to infra.env (local only, do NOT commit):"
echo "DATA_VOLUME_ID=$VOLUME_ID"
echo
echo "Next: run the mount/format script on the EC2 instance."
