#!/usr/bin/env bash
set -euo pipefail
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
: "${IGW_ID:?Set IGW_ID}"
: "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"
: "${PRIVATE_SUBNET_ID:?Set PRIVATE_SUBNET_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"

ensure_route_table() {
  local name="$1" subnet="$2" public="$3" id assoc
  id=$(aws ec2 describe-route-tables --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" \
    --query 'RouteTables[0].RouteTableId' --output text)
  if [[ "$id" == "None" || -z "$id" ]]; then
    id=$(aws ec2 create-route-table --region "$AWS_REGION" --vpc-id "$VPC_ID" \
      --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=$name},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Owner,Value=jana},{Key=ManagedBy,Value=configure-routes.sh},{Key=Teardown,Value=true}]" \
      --query 'RouteTable.RouteTableId' --output text)
  fi
  if [[ "$public" == "yes" ]]; then
    local route
    route=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$id" \
      --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
    if [[ "$route" == "None" || -z "$route" ]]; then
      aws ec2 create-route --region "$AWS_REGION" --route-table-id "$id" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID"
    elif [[ "$route" != "$IGW_ID" ]]; then
      echo "Error: public default route points to unexpected target $route" >&2; exit 1
    fi
  fi
  assoc=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$id" \
    --query "RouteTables[0].Associations[?SubnetId=='$subnet'].RouteTableAssociationId | [0]" --output text)
  if [[ "$assoc" == "None" || -z "$assoc" ]]; then
    aws ec2 associate-route-table --region "$AWS_REGION" --route-table-id "$id" --subnet-id "$subnet" >/dev/null
  fi
  printf '%s' "$id"
}
PUBLIC_ROUTE_TABLE_ID=$(ensure_route_table "clf-${ENV_NAME}-rtb-public" "$PUBLIC_SUBNET_ID" yes)
PRIVATE_ROUTE_TABLE_ID=$(ensure_route_table "clf-${ENV_NAME}-rtb-private" "$PRIVATE_SUBNET_ID" no)
echo "PUBLIC_ROUTE_TABLE_ID=$PUBLIC_ROUTE_TABLE_ID"
echo "PRIVATE_ROUTE_TABLE_ID=$PRIVATE_ROUTE_TABLE_ID"
echo "Only the public route table has an Internet Gateway default route; no NAT Gateway is created."
