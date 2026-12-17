#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"; : "${IGW_ID:?Set IGW_ID}"; : "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"; : "${PRIVATE_SUBNET_ID:?Set PRIVATE_SUBNET_ID}"
ENV_NAME="${ENV_NAME:-lab}"; AWS_REGION="${AWS_REGION:-us-east-1}"
ensure_rtb(){ local name="$1" subnet="$2" public="$3" id assoc route; id=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" --query 'RouteTables[0].RouteTableId' --output text)
 if [[ "$id" == None || -z "$id" ]]; then id=$(aws ec2 create-route-table --region "$AWS_REGION" --vpc-id "$VPC_ID" --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=$name},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:configure-routes.sh},{Key=Teardown,Value=true}]" --query 'RouteTable.RouteTableId' --output text); fi
 assoc=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$subnet" --query 'RouteTables[0].RouteTableId' --output text)
 if [[ "$assoc" == None || -z "$assoc" ]]; then aws ec2 associate-route-table --region "$AWS_REGION" --route-table-id "$id" --subnet-id "$subnet" >/dev/null; elif [[ "$assoc" != "$id" ]]; then echo "Subnet $subnet already associated with $assoc" >&2; exit 1; fi
 route=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$id" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
 if [[ "$public" == yes ]]; then if [[ "$route" == None || -z "$route" ]]; then aws ec2 create-route --region "$AWS_REGION" --route-table-id "$id" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID"; elif [[ "$route" != "$IGW_ID" ]]; then echo "Public route points to $route" >&2; exit 1; fi
 else [[ "$route" == None || -z "$route" ]] || { echo "Private subnet has default route $route; refusing to continue" >&2; exit 1; }; fi
 echo "$id"
}
PUBLIC_ROUTE_TABLE_ID=$(ensure_rtb "clf-$ENV_NAME-rtb-public" "$PUBLIC_SUBNET_ID" yes)
PRIVATE_ROUTE_TABLE_ID=$(ensure_rtb "clf-$ENV_NAME-rtb-private" "$PRIVATE_SUBNET_ID" no)
echo "PUBLIC_ROUTE_TABLE_ID=$PUBLIC_ROUTE_TABLE_ID"; echo "PRIVATE_ROUTE_TABLE_ID=$PRIVATE_ROUTE_TABLE_ID"
