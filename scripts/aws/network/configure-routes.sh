#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
ENV_NAME="${ENV_NAME:-lab}"
# Plan v2 naming convention: clf-lab-<component>. Keep ENV_NAME=lab for this course lab.
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
: "${IGW_ID:?Set IGW_ID}"
: "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"
: "${PRIVATE_SUBNET_ID:?Set PRIVATE_SUBNET_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"

ensure_route_table() {
  local name="$1" subnet="$2" is_public="$3" id existing_assoc assoc_state route_target
  id=$(aws ec2 describe-route-tables --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" \
    --query 'RouteTables[0].RouteTableId' --output text)
  if [[ "$id" == "None" || -z "$id" ]]; then
    id=$(aws ec2 create-route-table --region "$AWS_REGION" --vpc-id "$VPC_ID" \
      --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=$name},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=configure-routes.sh},{Key=Teardown,Value=true}]" \
      --query 'RouteTable.RouteTableId' --output text)
  fi
  existing_assoc=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$subnet" \
    --query 'RouteTables[0].RouteTableId' --output text)
  if [[ "$existing_assoc" != "None" && -n "$existing_assoc" ]]; then
    [[ "$existing_assoc" == "$id" ]] || { echo "Error: subnet $subnet is already associated with route table $existing_assoc; refusing to replace it automatically." >&2; exit 1; }
  else
    aws ec2 associate-route-table --region "$AWS_REGION" --route-table-id "$id" --subnet-id "$subnet" >/dev/null
  fi
  if [[ "$is_public" == "yes" ]]; then
    route_target=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$id" \
      --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
    if [[ "$route_target" == "None" || -z "$route_target" ]]; then
      aws ec2 create-route --region "$AWS_REGION" --route-table-id "$id" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID"
    elif [[ "$route_target" != "$IGW_ID" ]]; then
      echo "Error: public default route points to $route_target, expected $IGW_ID." >&2; exit 1
    fi
  else
    route_target=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$id" \
      --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
    [[ "$route_target" == "None" || -z "$route_target" ]] || { echo "Error: private route table has a default route ($route_target); remove it manually before continuing." >&2; exit 1; }
  fi
  printf '%s' "$id"
}
PUBLIC_ROUTE_TABLE_ID=$(ensure_route_table "clf-${ENV_NAME}-rtb-public" "$PUBLIC_SUBNET_ID" yes)
PRIVATE_ROUTE_TABLE_ID=$(ensure_route_table "clf-${ENV_NAME}-rtb-private" "$PRIVATE_SUBNET_ID" no)
echo "PUBLIC_ROUTE_TABLE_ID=$PUBLIC_ROUTE_TABLE_ID"
echo "PRIVATE_ROUTE_TABLE_ID=$PRIVATE_ROUTE_TABLE_ID"
echo "Only the public route table has an IGW default route; no NAT Gateway is created."
