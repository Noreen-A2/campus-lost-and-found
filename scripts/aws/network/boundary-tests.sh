#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
for v in INSTANCE_ID ADMIN_CIDR SSH_KEY_PATH NON_ADMIN_PROBE_HOST NON_ADMIN_PROBE_USER NON_ADMIN_PROBE_CIDR; do
  [[ -n "${!v:-}" ]] || { echo "Set $v in infra.env" >&2; exit 2; }
done
[[ "$ADMIN_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo "ADMIN_CIDR must be an IPv4 /32" >&2; exit 2; }
[[ "$NON_ADMIN_PROBE_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo "NON_ADMIN_PROBE_CIDR must be an IPv4 /32" >&2; exit 2; }
[[ "$NON_ADMIN_PROBE_CIDR" != "$ADMIN_CIDR" ]] || { echo "Non-admin probe CIDR must differ from ADMIN_CIDR" >&2; exit 2; }
for cmd in aws curl nc ssh; do command -v "$cmd" >/dev/null 2>&1 || { echo "Missing required command: $cmd" >&2; exit 2; }; done
[[ -f "$SSH_KEY_PATH" ]] || { echo "SSH private key not found: $SSH_KEY_PATH" >&2; exit 2; }
NON_ADMIN_PROBE_KEY_PATH="${NON_ADMIN_PROBE_KEY_PATH:-$SSH_KEY_PATH}"
[[ -f "$NON_ADMIN_PROBE_KEY_PATH" ]] || { echo "Probe SSH key not found: $NON_ADMIN_PROBE_KEY_PATH" >&2; exit 2; }
AWS_REGION="${AWS_REGION:-us-east-1}"; SSH_USER="${SSH_USER:-ubuntu}"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -i "$SSH_KEY_PATH")
PROBE_SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -i "$NON_ADMIN_PROBE_KEY_PATH")
fail=0
pass(){ printf 'PASS: %s\n' "$1"; }
bad(){ printf 'FAIL: %s\n' "$1" >&2; fail=1; }
expect_closed(){ local label="$1" host="$2" port="$3"; if nc -z -w 4 "$host" "$port" >/dev/null 2>&1; then bad "$label (unexpectedly reachable)"; else pass "$label (blocked)"; fi; }
PUBLIC_IP=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
[[ -n "$PUBLIC_IP" && "$PUBLIC_IP" != None ]] || { echo "Instance has no public IPv4 address" >&2; exit 2; }
if curl --fail --silent --show-error --max-time 8 "http://$PUBLIC_IP/" >/dev/null 2>&1; then pass "HTTP/80 from administrator workstation"; else bad "HTTP/80 from administrator workstation"; fi
ADMIN_SSH_OK=0
if ssh "${SSH_OPTS[@]}" "$SSH_USER@$PUBLIC_IP" 'true' >/dev/null 2>&1; then pass "SSH/22 from administrator workstation"; ADMIN_SSH_OK=1; else bad "SSH/22 from administrator workstation"; fi
expect_closed "external PostgreSQL/5432" "$PUBLIC_IP" 5432
expect_closed "unlisted TCP/2222" "$PUBLIC_IP" 2222
PROBE_TARGET="$NON_ADMIN_PROBE_USER@$NON_ADMIN_PROBE_HOST"
if ! ssh "${PROBE_SSH_OPTS[@]}" "$PROBE_TARGET" 'command -v nc >/dev/null 2>&1' >/dev/null 2>&1; then
  bad "non-admin probe host is not reachable or does not have nc"
else
  if ssh "${PROBE_SSH_OPTS[@]}" "$PROBE_TARGET" "nc -z -w 4 '$PUBLIC_IP' 22" >/dev/null 2>&1; then bad "SSH/22 from non-admin probe host (unexpectedly reachable)"; else pass "SSH/22 from non-admin probe host (blocked)"; fi
fi
if [[ "$ADMIN_SSH_OK" -eq 1 ]]; then
  if ssh "${SSH_OPTS[@]}" "$SSH_USER@$PUBLIC_IP" "sudo ss -tlnp | awk 'NR>1 {print \$4}' | grep -Eq '(^|:)5432$'"; then bad "host has a listening TCP/5432 socket"; else pass "host has no published/listening TCP/5432 socket"; fi
else
  bad "cannot verify host TCP/5432 listener because administrator SSH failed"
fi
echo "Expected outcomes: 2 allowed probes and 3 blocked probes, plus the host socket check."
echo "Non-admin probe source is configured as $NON_ADMIN_PROBE_CIDR (not $ADMIN_CIDR)."
[[ "$fail" -eq 0 ]]
