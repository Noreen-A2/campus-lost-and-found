#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"
: "${TEAM_CIDR:?Set TEAM_CIDR to the administrator IPv4 /32}"
AWS_REGION="${AWS_REGION:-us-east-1}"
ENV_NAME="${ENV_NAME:-lab}"
[[ "$TEAM_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo 'TEAM_CIDR must be IPv4 /32' >&2; exit 1; }
SG_NAME="clf-${ENV_NAME}-sg-mcp-https"
SG_ID=$(aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$SG_NAME" --query 'SecurityGroups[0].GroupId' --output text)
if [[ "$SG_ID" == None || -z "$SG_ID" ]]; then
 SG_ID=$(aws ec2 create-security-group --region "$AWS_REGION" --group-name "$SG_NAME" --description 'MCP HTTPS only; admin SSH restricted' --vpc-id "$VPC_ID" --query GroupId --output text)
 aws ec2 create-tags --region "$AWS_REGION" --resources "$SG_ID" --tags \
   Key=Name,Value="$SG_NAME" \
   Key=Project,Value=campus-lost-and-found \
   Key=Course,Value=CSE363 \
   Key=Environment,Value="$ENV_NAME" \
   Key=Component,Value=mcp-network \
   Key=Author,Value=jana \
   Key=Operator,Value=noreen \
   Key=ManagedBy,Value=update-sg-mcp-https.sh \
   Key=Teardown,Value=true
fi
# Dedicated group: reconcile only this group, never the core web SG.
PERMS=$(printf '[{"IpProtocol":"tcp","FromPort":443,"ToPort":443,"IpRanges":[{"CidrIp":"0.0.0.0/0","Description":"Public HTTPS via Caddy"}]},{"IpProtocol":"tcp","FromPort":22,"ToPort":22,"IpRanges":[{"CidrIp":"%s","Description":"Administrator SSH only"}]}]' "$TEAM_CIDR")
OLD=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
if [[ "$OLD" != '[]' && "$OLD" != 'null' ]]; then aws ec2 revoke-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --ip-permissions "$OLD"; fi
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --ip-permissions "$PERMS"
echo "MCP_SG_ID=$SG_ID"
