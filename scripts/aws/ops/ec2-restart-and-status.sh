#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose:
# Start the project EC2 instance and verify its application health endpoint.
#
# Required configuration:
# AWS_REGION and INSTANCE_ID in infra.env.
# DUCKDNS_DOMAIN (bare name or FQDN) and DUCKDNS_TOKEN are required for DNS refresh.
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

command -v getent >/dev/null 2>&1 || {
  echo "ERROR: getent is required to verify DuckDNS resolution." >&2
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

# DuckDNS accepts the subdomain label (without .duckdns.org).
: "${DUCKDNS_DOMAIN:?Set DUCKDNS_DOMAIN in infra.env}"
: "${DUCKDNS_TOKEN:?Set DUCKDNS_TOKEN in infra.env}"

DUCKDNS_SUBDOMAIN="${DUCKDNS_DOMAIN%.duckdns.org}"
DUCKDNS_HOST="${DUCKDNS_SUBDOMAIN}.duckdns.org"

if [[ ! "$DUCKDNS_SUBDOMAIN" =~ ^[a-zA-Z0-9-]+$ ]]; then
  echo "ERROR: DUCKDNS_DOMAIN must be a DuckDNS subdomain, with or without .duckdns.org." >&2
  exit 1
fi

echo "Updating DuckDNS record for $DUCKDNS_HOST..."
DUCKDNS_RESPONSE="$(curl --fail --silent --show-error --get \
  --data-urlencode "domains=$DUCKDNS_SUBDOMAIN" \
  --data-urlencode "token=$DUCKDNS_TOKEN" \
  --data-urlencode "ip=$PUBLIC_IP" \
  "https://www.duckdns.org/update")"

if [[ "$DUCKDNS_RESPONSE" != "OK" ]]; then
  echo "ERROR: DuckDNS did not confirm the update (response: $DUCKDNS_RESPONSE)." >&2
  exit 1
fi

echo "DuckDNS accepted the IP update. Verifying DNS resolution..."
DNS_OK=false
for attempt in {1..12}; do
  if getent ahostsv4 "$DUCKDNS_HOST" | awk '{print $1}' | grep -Fxq "$PUBLIC_IP"; then
    DNS_OK=true
    break
  fi
  echo "DNS has not propagated to the new IP yet (attempt $attempt/12). Retrying in 5 seconds..."
  sleep 5
done

if [[ "$DNS_OK" != true ]]; then
  echo "ERROR: $DUCKDNS_HOST did not resolve to the new EC2 public IP yet." >&2
  exit 1
fi

echo "SUCCESS: $DUCKDNS_HOST resolves to the current EC2 public IP."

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
