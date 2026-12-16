#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
ENV_NAME="${ENV_NAME:-lab}"
# Plan v2 naming convention: clf-lab-<component>. Keep ENV_NAME=lab for this course lab.
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
: "${TEAM_CIDR:?Set TEAM_CIDR to the administrator public IPv4 address in /32 format}"
AWS_REGION="${AWS_REGION:-us-east-1}"
SG_NAME="clf-${ENV_NAME}-sg-web"
if [[ ! "$TEAM_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then echo "Error: TEAM_CIDR must be an IPv4 /32." >&2; exit 1; fi
IP=${TEAM_CIDR%/32}; IFS=. read -r a b c d <<< "$IP"
for octet in "$a" "$b" "$c" "$d"; do (( 10#$octet <= 255 )) || { echo "Error: invalid IPv4 octet in TEAM_CIDR." >&2; exit 1; }; done
SG_ID=$(aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$SG_NAME" --query 'SecurityGroups[0].GroupId' --output text)
if [[ "$SG_ID" == "None" || -z "$SG_ID" ]]; then
  SG_ID=$(aws ec2 create-security-group --region "$AWS_REGION" --group-name "$SG_NAME" --description "Campus Lost and Found web instance security group" --vpc-id "$VPC_ID" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=$SG_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=create-security-groups.sh},{Key=Teardown,Value=true}]" --query GroupId --output text)
fi
# Reconcile ingress on this project-dedicated SG: remove all current inbound rules,
# then add only the approved HTTP and administrator SSH rules.
current_rules=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
if [[ "$current_rules" != "[]" ]]; then
  aws ec2 revoke-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --ip-permissions "$current_rules"
fi
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 80 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 22 --cidr "$TEAM_CIDR"
echo "SG_ID=$SG_ID"
echo "Inbound policy reconciled: TCP 80 from 0.0.0.0/0; TCP 22 from $TEAM_CIDR only."
echo "No inbound rules remain for TCP 5432 or TCP 8000; IPv6 ingress is also removed."
