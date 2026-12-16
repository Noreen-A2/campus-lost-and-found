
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

echo
echo "SUCCESS: Volume created and attached."
echo "Volume ID: $VOLUME_ID"
echo "Add this to infra.env (local only, do NOT commit):"
echo "DATA_VOLUME_ID=$VOLUME_ID"
echo
echo "Next: run the mount/format script on the EC2 instance."
