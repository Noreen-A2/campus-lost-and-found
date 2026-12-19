#!/usr/bin/env bash
set -euo pipefail
# Purpose : T6.1 external 5432 unreachable, T6.2 SG has only 80 + admin /32 22,
#           T6.3 iam:CreateUser denied (Nour's script), T6.4 no NAT gateway / Elastic IP.
# Needs   : infra.env keys APP_BASE_URL SG_ID VPC_ID ADMIN_CIDR AWS_REGION; aws CLI (Noreen), nc.
#           T6.1 must run from OUTSIDE AWS. Jana's boundary-tests.sh is referenced, not duplicated.
# Usage   : bash tests/aws/t6_network_iam_boundary.sh
# Expected: all [ok]. NOTE: in the MCP phase the SG changes (443 replaces 80); rerun is then not valid.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
need_cmd aws; need_cmd nc; need_var APP_BASE_URL; need_var SG_ID; need_var VPC_ID; need_var ADMIN_CIDR
REGION="${AWS_REGION:-us-east-1}"
start_log t6_network_iam_boundary
HOST="${APP_BASE_URL#*://}"; HOST="${HOST%%[:/]*}"

step "T6.1 TCP 5432 from this machine (must be outside AWS)"
if nc -z -w 5 "$HOST" 5432 >/dev/null 2>&1; then err "T6.1 5432 is reachable"; else ok "T6.1 5432 refused/timed out"; fi

step "T6.2 security group inbound rules"
rules="$(aws ec2 describe-security-groups --region "$REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions[].[FromPort,ToPort,IpRanges[0].CidrIp,length(IpRanges)]' --output text | sort)"
expected="$(printf '22\t22\t%s\t1\n80\t80\t0.0.0.0/0\t1\n' "$ADMIN_CIDR" | sort)"
if [[ "$rules" == "$expected" ]]; then ok "T6.2 only TCP 80 (public) and TCP 22 (admin /32)"; else err "T6.2 unexpected rules: $rules"; fi

step "T6.3 iam:CreateUser denied (test-denied-iam.sh)"
if bash "$REPO_ROOT/scripts/aws/storage/test-denied-iam.sh"; then ok "T6.3 AccessDenied as expected"; else err "T6.3 not denied / script failed"; fi

step "T6.4 no NAT Gateway and no Elastic IP"
nat="$(aws ec2 describe-nat-gateways --region "$REGION" --filter "Name=vpc-id,Values=$VPC_ID" "Name=state,Values=pending,available" --query 'length(NatGateways)' --output text)"
eip="$(aws ec2 describe-addresses --region "$REGION" --query 'length(Addresses)' --output text)"
expect_eq "T6.4 NAT gateways" "$nat" 0
expect_eq "T6.4 Elastic IPs" "$eip" 0
info "also run (Jana): scripts/aws/network/boundary-tests.sh and attach its output"
finish
