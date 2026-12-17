#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
for v in INSTANCE_ID ADMIN_CIDR; do [[ -n "${!v:-}" ]] || { echo "Set $v in infra.env" >&2; exit 2; }; done
: "${SSH_KEY_PATH:?Set SSH_KEY_PATH to the admin private key path}"
: "${NON_ADMIN_PROBE_HOST:?Set NON_ADMIN_PROBE_HOST to a separate non-admin test host}"
: "${NON_ADMIN_PROBE_USER:?Set NON_ADMIN_PROBE_USER}"
AWS_REGION="${AWS_REGION:-us-east-1}"; SSH_USER="${SSH_USER:-ubuntu}"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -i "$SSH_KEY_PATH")
fail=0
pass(){ printf 'PASS: %s\n' "$1"; }
bad(){ printf 'FAIL: %s\n' "$1" >&2; fail=1; }
expect_closed(){ local label="$1" host="$2" port="$3"; if nc -z -w 4 "$host" "$port" >/dev/null 2>&1; then bad "$label (unexpectedly reachable)"; else pass "$label (blocked)"; fi; }
PUBLIC_IP=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
[[ -n "$PUBLIC_IP" && "$PUBLIC_IP" != None ]] || { echo "Instance has no public IPv4 address" >&2; exit 2; }
if curl --fail --silent --show-error --max-time 8 "http://$PUBLIC_IP/" >/dev/null 2>&1; then pass "HTTP/80 from admin workstation"; else bad "HTTP/80 from admin workstation"; fi
if ssh "${SSH_OPTS[@]}" "$SSH_USER@$PUBLIC_IP" 'true' >/dev/null 2>&1; then pass "SSH/22 from admin workstation"; else bad "SSH/22 from admin workstation"; fi
expect_closed "external PostgreSQL/5432" "$PUBLIC_IP" 5432
expect_closed "unlisted TCP/2222" "$PUBLIC_IP" 2222
if ssh "${SSH_OPTS[@]}" "$NON_ADMIN_PROBE_USER@$NON_ADMIN_PROBE_HOST" "nc -z -w 4 '$PUBLIC_IP' 22" >/dev/null 2>&1; then
  bad "SSH/22 from non-admin probe host (unexpectedly reachable)"
else
  pass "SSH/22 from non-admin probe host (blocked)"
fi
if ssh "${SSH_OPTS[@]}" "$SSH_USER@$PUBLIC_IP" "sudo ss -tlnp | awk 'NR>1 {print \$4}' | grep -Eq '(^|:)5432$'"; then
  bad "host has no published/listening TCP/5432 socket"
else
  pass "host has no published/listening TCP/5432 socket"
fi
echo "Boundary checks complete; one blocked SSH probe originates from the configured separate host."
[[ "$fail" -eq 0 ]]
