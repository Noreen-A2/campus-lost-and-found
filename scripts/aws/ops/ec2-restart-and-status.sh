#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose:
# Start the project EC2 instance, optionally refresh its DuckDNS record, and
# verify the application health endpoint for the current deployment mode.
#
# Required configuration (infra.env):
#   AWS_REGION, INSTANCE_ID
#   DEPLOY_MODE      core (default) | mcp
#   DUCKDNS_DOMAIN   DuckDNS subdomain, with or without .duckdns.org
#   DUCKDNS_TOKEN    DuckDNS token (secret; never printed)
#
# Modes:
#   core  Health check over http://<public-ip>/health (compose.yaml publishes 80).
#         DuckDNS is optional: set both DUCKDNS_DOMAIN and DUCKDNS_TOKEN to refresh
#         the record, or leave both empty to skip it.
#   mcp   Port 80 is closed and Caddy serves 443, so DuckDNS is required and the
#         health check uses https://<duckdns-host>/health.
#   Setting only one of DUCKDNS_DOMAIN / DUCKDNS_TOKEN is an error in both modes.
#
# Usage:
#   bash scripts/aws/ops/ec2-restart-and-status.sh
#
# Expected output:
#   EC2 state, public IP, DuckDNS result (if configured) and a successful /health.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"

fail() { echo "[error] $*" >&2; exit 1; }

[[ -f "$CONFIG_FILE" ]] || fail "infra.env not found. Copy infra.env.example to infra.env first."

# shellcheck disable=SC1090
source "$CONFIG_FILE"

: "${AWS_REGION:=us-east-1}"
: "${INSTANCE_ID:?Set INSTANCE_ID in infra.env}"
DEPLOY_MODE="${DEPLOY_MODE:-core}"
DUCKDNS_DOMAIN="${DUCKDNS_DOMAIN:-}"
DUCKDNS_TOKEN="${DUCKDNS_TOKEN:-}"

command -v aws >/dev/null 2>&1 || fail "AWS CLI is not installed."
command -v curl >/dev/null 2>&1 || fail "curl is not installed."

[[ "$INSTANCE_ID" =~ ^i-[0-9a-f]+$ ]] || fail "Invalid INSTANCE_ID."

# ---------- validate DNS configuration before touching the instance ----------
case "$DEPLOY_MODE" in
  core|mcp) ;;
  *) fail "DEPLOY_MODE must be 'core' or 'mcp' (got '$DEPLOY_MODE')." ;;
esac

DNS_REFRESH=false
if [[ -n "$DUCKDNS_DOMAIN" && -n "$DUCKDNS_TOKEN" ]]; then
  DNS_REFRESH=true
elif [[ -n "$DUCKDNS_DOMAIN" ]]; then
  fail "Incomplete DuckDNS configuration: DUCKDNS_DOMAIN is set but DUCKDNS_TOKEN is empty. Set both, or clear both for core mode."
elif [[ -n "$DUCKDNS_TOKEN" ]]; then
  fail "Incomplete DuckDNS configuration: DUCKDNS_TOKEN is set but DUCKDNS_DOMAIN is empty. Set both, or clear both for core mode."
elif [[ "$DEPLOY_MODE" == "mcp" ]]; then
  fail "DEPLOY_MODE=mcp needs DUCKDNS_DOMAIN and DUCKDNS_TOKEN: port 80 is closed and /health is served over HTTPS on the DuckDNS name."
fi

if [[ "$DNS_REFRESH" == true ]]; then
  DUCKDNS_SUBDOMAIN="${DUCKDNS_DOMAIN%.duckdns.org}"
  [[ "$DUCKDNS_SUBDOMAIN" =~ ^[A-Za-z0-9-]+$ ]] ||
    fail "DUCKDNS_DOMAIN must be a DuckDNS subdomain, with or without .duckdns.org."
  [[ "$DUCKDNS_TOKEN" =~ ^[A-Za-z0-9-]+$ ]] ||
    fail "DUCKDNS_TOKEN has unexpected characters (value not shown)."
  DUCKDNS_HOST="${DUCKDNS_SUBDOMAIN}.duckdns.org"
  command -v getent >/dev/null 2>&1 || fail "getent is required to verify DuckDNS resolution."
fi

echo "[step] mode: $DEPLOY_MODE | DuckDNS refresh: $DNS_REFRESH"

# ---------- start the instance ----------
echo "[step] checking EC2 instance $INSTANCE_ID"
INSTANCE_INFO="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].[State.Name,Tags[?Key==`Project`].Value | [0]]' \
  --output text)"
read -r INSTANCE_STATE INSTANCE_PROJECT <<< "$INSTANCE_INFO"

[[ "$INSTANCE_PROJECT" == "campus-lost-and-found" ]] || fail "Instance Project tag does not match this project."

case "$INSTANCE_STATE" in
  stopped)
    echo "[step] starting EC2 instance"
    aws ec2 start-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" >/dev/null
    ;;
  running)
    echo "[ok] instance is already running"
    ;;
  *)
    fail "Instance state is '$INSTANCE_STATE'. Expected stopped or running."
    ;;
esac

echo "[step] waiting for running state and status checks"
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$INSTANCE_ID"
aws ec2 wait instance-status-ok --region "$AWS_REGION" --instance-ids "$INSTANCE_ID"

PUBLIC_IP=""
for _ in {1..12}; do
  PUBLIC_IP="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)"
  [[ "$PUBLIC_IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] && break
  echo "[step] public IP not available yet; retrying in 5 s"
  PUBLIC_IP=""
  sleep 5
done
[[ -n "$PUBLIC_IP" ]] || fail "Instance has no public IPv4 address."
echo "[ok] EC2 public IP: $PUBLIC_IP"

# ---------- optional DuckDNS refresh ----------
if [[ "$DNS_REFRESH" == true ]]; then
  echo "[step] updating DuckDNS record for $DUCKDNS_HOST"
  # The token goes to curl on stdin (a curl config), so it is never on the
  # command line (ps), in curl error messages, or in this script's output.
  DUCKDNS_RESPONSE="$(printf 'url = "https://www.duckdns.org/update?domains=%s&token=%s&ip=%s"\n' \
      "$DUCKDNS_SUBDOMAIN" "$DUCKDNS_TOKEN" "$PUBLIC_IP" |
    curl --silent --fail --max-time 20 --config - 2>/dev/null)" ||
    fail "DuckDNS update request failed (network or HTTP error; token not shown)."
  case "$DUCKDNS_RESPONSE" in
    OK) echo "[ok] DuckDNS accepted the new IP" ;;
    KO) fail "DuckDNS rejected the update (KO). Check DUCKDNS_DOMAIN and DUCKDNS_TOKEN." ;;
    *)  fail "Unexpected DuckDNS response (not shown)." ;;
  esac

  echo "[step] waiting for $DUCKDNS_HOST to resolve to $PUBLIC_IP"
  DNS_OK=false
  for attempt in {1..12}; do
    if getent ahostsv4 "$DUCKDNS_HOST" | awk '{print $1}' | grep -Fx "$PUBLIC_IP" >/dev/null; then
      DNS_OK=true
      break
    fi
    echo "[step] DNS not updated yet (attempt $attempt/12); retrying in 5 s"
    sleep 5
  done
  [[ "$DNS_OK" == true ]] || fail "$DUCKDNS_HOST does not resolve to $PUBLIC_IP yet."
  echo "[ok] $DUCKDNS_HOST resolves to the current public IP"
fi

# ---------- health check for the deployment mode ----------
if [[ "$DEPLOY_MODE" == "mcp" ]]; then
  HEALTH_URL="https://${DUCKDNS_HOST}/health"
else
  HEALTH_URL="http://${PUBLIC_IP}/health"
fi
echo "[step] checking application health: $HEALTH_URL"

HEALTH_OK=false
for attempt in {1..18}; do
  if curl --fail --silent --connect-timeout 5 --max-time 10 "$HEALTH_URL" >/dev/null 2>&1; then
    HEALTH_OK=true
    break
  fi
  echo "[step] health check attempt $attempt/18 failed; retrying in 10 s"
  sleep 10
done
[[ "$HEALTH_OK" == true ]] || fail "EC2 is running, but $HEALTH_URL did not return 200."

echo
echo "[ok] EC2 instance is running and /health is responding"
echo "Mode: $DEPLOY_MODE"
echo "Instance ID: $INSTANCE_ID"
echo "Public IP: $PUBLIC_IP"
echo "Health URL: $HEALTH_URL"
