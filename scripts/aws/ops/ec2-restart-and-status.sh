#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose:
# Start the project EC2 instance and verify its application health endpoint.
#
# Required configuration:
# AWS_REGION and INSTANCE_ID in infra.env.
#
# Usage:
# bash scripts/aws/ops/ec2-restart-and-status.sh
#
# Expected output:
# EC2 instance state, public IP, and successful /health response.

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
: "${INSTANCE_ID:?Set INSTANCE_ID in infra.env}"

command -v aws >/dev/null 2>&1 || {
  echo "ERROR: AWS CLI is not installed." >&2
  exit 1
}

command -v curl >/dev/null 2>&1 || {
  echo "ERROR: curl is not installed." >&2
  exit 1
}

if [[ ! "$INSTANCE_ID" =~ ^i-[0-9a-f]+$ ]]; then
  echo "ERROR: Invalid INSTANCE_ID." >&2
  exit 1
fi

echo "Checking EC2 instance: $INSTANCE_ID"

INSTANCE_INFO="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].[State.Name,Tags[?Key==`Project`].Value | [0]]' \
  --output text)"

read -r INSTANCE_STATE INSTANCE_PROJECT <<< "$INSTANCE_INFO"

if [[ "$INSTANCE_PROJECT" != "campus-lost-and-found" ]]; then
  echo "ERROR: Instance Project tag does not match this project." >&2
  exit 1
fi

case "$INSTANCE_STATE" in
  stopped)
    echo "Starting EC2 instance..."
    aws ec2 start-instances \
      --region "$AWS_REGION" \
      --instance-ids "$INSTANCE_ID" >/dev/null
    ;;
  running)
    echo "Instance is already running."
    ;;
  *)
    echo "ERROR: Instance state is '$INSTANCE_STATE'. Expected stopped or running." >&2
    exit 1
    ;;
esac

echo "Waiting for EC2 instance to enter running state..."
aws ec2 wait instance-running \
  --region "$AWS_REGION" \
  --instance-ids "$INSTANCE_ID"

echo "Waiting for EC2 status checks..."
aws ec2 wait instance-status-ok \
  --region "$AWS_REGION" \
  --instance-ids "$INSTANCE_ID"

PUBLIC_IP=""

echo "Retrieving EC2 public IP..."

for attempt in {1..12}; do
  PUBLIC_IP="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)"

  if [[ -n "$PUBLIC_IP" && "$PUBLIC_IP" != "None" ]]; then
    break
  fi

  echo "Public IP not available yet. Retrying in 5 seconds..."
  sleep 5
done

if [[ -z "$PUBLIC_IP" || "$PUBLIC_IP" == "None" ]]; then
  echo "ERROR: Instance has no public IP address." >&2
  exit 1
fi

echo "EC2 Public IP: $PUBLIC_IP"

HEALTH_URL="http://${PUBLIC_IP}/health"
echo "Checking application health: $HEALTH_URL"

HEALTH_OK=false

for attempt in {1..18}; do
  if curl --fail --silent \
      --connect-timeout 5 \
      --max-time 10 \
      "$HEALTH_URL" >/dev/null 2>&1; then
    HEALTH_OK=true
    break
  fi

  echo "Health check attempt $attempt/18 failed. Retrying in 10 seconds..."
  sleep 10
done

if [[ "$HEALTH_OK" != true ]]; then
  echo "ERROR: EC2 is running, but /health did not respond successfully." >&2
  exit 1
fi

echo
echo "SUCCESS: EC2 instance is running and /health is responding."
echo "Instance ID: $INSTANCE_ID"
echo "Public IP: $PUBLIC_IP"
echo "Health URL: $HEALTH_URL"
