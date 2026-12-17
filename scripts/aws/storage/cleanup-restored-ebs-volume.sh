#!/usr/bin/env bash
set -Eeuo pipefail

# Detach and delete the volume created by restore-ebs-snapshot.sh.
#
# Why: the restored volume is a block copy, so its ext4 filesystem has the SAME
# UUID as the original data volume. While both are attached, a reboot can make
# the UUID=... entry in /etc/fstab mount the restored copy at /mnt/data. It also
# costs money until it is deleted. Run this as soon as the restore evidence is
# captured, and always before rebooting the instance.
#
# First, ON THE EC2 INSTANCE:   sudo umount /mnt/data-restore
# Then, on the operator machine:
#   bash scripts/aws/storage/cleanup-restored-ebs-volume.sh --unmounted
#
# Only a volume tagged by restore-ebs-snapshot.sh is accepted; the original
# data volume and the snapshot are never touched.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ -f "$CONFIG_FILE" ]] || fail "infra.env not found. Copy infra.env.example to infra.env first."
# shellcheck disable=SC1090
source "$CONFIG_FILE"

: "${AWS_REGION:=us-east-1}"
: "${ENV_NAME:=lab}"

CONFIRMED_UNMOUNTED="false"
for arg in "$@"; do
  case "$arg" in
    --unmounted) CONFIRMED_UNMOUNTED="true" ;;
    vol-*) RESTORED_VOLUME_ID="$arg" ;;
    *) fail "Usage: bash $0 [vol-id] [--unmounted]" ;;
  esac
done

command -v aws >/dev/null 2>&1 || fail "AWS CLI is not installed."

RESTORED_VOLUME_ID="${RESTORED_VOLUME_ID:-}"
[[ "$RESTORED_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]] ||
  fail "Set RESTORED_VOLUME_ID in infra.env (printed by restore-ebs-snapshot.sh) or pass it as an argument."

if [[ "$RESTORED_VOLUME_ID" == "${DATA_VOLUME_ID:-}" ]]; then
  fail "RESTORED_VOLUME_ID equals DATA_VOLUME_ID. Refusing to delete the original data volume."
fi

echo "Checking restored volume $RESTORED_VOLUME_ID..."

# Backticks below are JMESPath literals, not shell expansions.
# shellcheck disable=SC2016
VOLUME_INFO="$(aws ec2 describe-volumes \
  --region "$AWS_REGION" \
  --volume-ids "$RESTORED_VOLUME_ID" \
  --query 'Volumes[0].[State,Attachments[0].InstanceId,Tags[?Key==`Name`].Value | [0],Tags[?Key==`ManagedBy`].Value | [0],Tags[?Key==`Project`].Value | [0]]' \
  --output text)"

read -r STATE ATTACHED_TO NAME_TAG MANAGED_BY PROJECT_TAG <<< "$VOLUME_INFO"

[[ "$PROJECT_TAG" == "campus-lost-and-found" ]] || fail "Volume is not tagged Project=campus-lost-and-found."
[[ "$NAME_TAG" == "clf-${ENV_NAME}-ebs-restored" ]] || fail "Volume Name tag is '$NAME_TAG', expected clf-${ENV_NAME}-ebs-restored."
[[ "$MANAGED_BY" == "script:restore-ebs-snapshot.sh" ]] || fail "Volume was not created by restore-ebs-snapshot.sh (ManagedBy=$MANAGED_BY)."

echo "Volume checks passed: $NAME_TAG, state $STATE."

if [[ "$STATE" == "in-use" ]]; then
  if [[ "$CONFIRMED_UNMOUNTED" != "true" ]]; then
    echo
    echo "The restored volume is still attached to $ATTACHED_TO."
    echo "1. On the instance run:  sudo umount /mnt/data-restore   (and check: findmnt /mnt/data-restore)"
    echo "2. Re-run this script with --unmounted"
    exit 2
  fi

  echo "Detaching from $ATTACHED_TO..."
  aws ec2 detach-volume \
    --region "$AWS_REGION" \
    --volume-id "$RESTORED_VOLUME_ID" >/dev/null

  aws ec2 wait volume-available \
    --region "$AWS_REGION" \
    --volume-ids "$RESTORED_VOLUME_ID"
  echo "Detached."
elif [[ "$STATE" != "available" ]]; then
  fail "Volume state is '$STATE'; expected in-use or available."
fi

echo "Deleting $RESTORED_VOLUME_ID..."
aws ec2 delete-volume \
  --region "$AWS_REGION" \
  --volume-id "$RESTORED_VOLUME_ID"

aws ec2 wait volume-deleted \
  --region "$AWS_REGION" \
  --volume-ids "$RESTORED_VOLUME_ID"

echo
echo "SUCCESS: restored volume $RESTORED_VOLUME_ID detached and deleted."
echo "The original data volume and the snapshot were not touched."
echo "Remove RESTORED_VOLUME_ID from your local infra.env."
