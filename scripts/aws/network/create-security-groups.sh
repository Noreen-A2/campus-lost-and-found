#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"; : "${ADMIN_CIDR:?Set ADMIN_CIDR to the administrator IPv4 /32}"
[[ "$ADMIN_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo 'ADMIN_CIDR must be IPv4 /32' >&2; exit 1; }
ENV_NAME="${ENV_NAME:-lab}"; AWS_REGION="${AWS_REGION:-us-east-1}"; NAME="clf-$ENV_NAME-sg-web"
SG_ID=$(aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$NAME" --query 'SecurityGroups[0].GroupId' --output text)
if [[ "$SG_ID" == None || -z "$SG_ID" ]]; then SG_ID=$(aws ec2 create-security-group --region "$AWS_REGION" --group-name "$NAME" --description 'Campus Lost and Found web security group' --vpc-id "$VPC_ID" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=$NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-security-groups.sh},{Key=Teardown,Value=true}]" --query GroupId --output text); fi
OLD=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
if [[ "$OLD" != '[]' && "$OLD" != 'null' ]]; then aws ec2 revoke-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --ip-permissions "$OLD"; fi
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 80 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 22 --cidr "$ADMIN_CIDR"
echo "SG_ID=$SG_ID"
