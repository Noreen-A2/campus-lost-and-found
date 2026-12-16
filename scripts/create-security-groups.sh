#!/usr/bin/env bash
set -euo pipefail
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
: "${TEAM_CIDR:?Set TEAM_CIDR to the administrator public IPv4 address in /32 format}"
AWS_REGION="${AWS_REGION:-us-east-1}"
SG_NAME="clf-${ENV_NAME}-sg-web"

if [[ ! "$TEAM_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]]; then
  echo "Error: TEAM_CIDR must be a single IPv4 address ending in /32." >&2; exit 1
fi
IP=${TEAM_CIDR%/32}; IFS=. read -r a b c d <<< "$IP"
for octet in "$a" "$b" "$c" "$d"; do
  (( 10#$octet <= 255 )) || { echo "Error: invalid IPv4 address in TEAM_CIDR." >&2; exit 1; }
done

SG_ID=$(aws ec2 describe-security-groups --region "$AWS_REGION" \
  --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$SG_NAME" \
  --query 'SecurityGroups[0].GroupId' --output text)
if [[ "$SG_ID" == "None" || -z "$SG_ID" ]]; then
  SG_ID=$(aws ec2 create-security-group --region "$AWS_REGION" --group-name "$SG_NAME" \
    --description "Campus Lost and Found web instance security group" --vpc-id "$VPC_ID" \
    --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=$SG_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-security-groups.sh},{Key=Teardown,Value=true}]" \
    --query GroupId --output text)
fi

ensure_ingress() {
  local port="$1" cidr="$2" exists
  exists=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" \
    --query "SecurityGroups[0].IpPermissions[?IpProtocol=='tcp' && FromPort==\`$port\` && ToPort==\`$port\`].IpRanges[?CidrIp=='$cidr'] | length(@)" --output text)
  if [[ "$exists" == "0" ]]; then
    aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port "$port" --cidr "$cidr"
  fi
}
ensure_ingress 80 0.0.0.0/0
ensure_ingress 22 "$TEAM_CIDR"
echo "SG_ID=$SG_ID"
echo "Allowed inbound: TCP 80 from 0.0.0.0/0; TCP 22 from $TEAM_CIDR only."
echo "No public inbound rules are added for TCP 5432 or TCP 8000."
