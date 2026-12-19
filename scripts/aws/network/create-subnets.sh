#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"; ENV_NAME="${ENV_NAME:-lab}"; AWS_REGION="${AWS_REGION:-us-east-1}"; AZ="${AWS_AZ:-us-east-1a}"
ensure_subnet(){ local cidr="$1" name="$2" public="$3" id actual; id=$(aws ec2 describe-subnets --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" --query 'Subnets[0].SubnetId' --output text)
 if [[ "$id" == None || -z "$id" ]]; then id=$(aws ec2 create-subnet --region "$AWS_REGION" --vpc-id "$VPC_ID" --cidr-block "$cidr" --availability-zone "$AZ" --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=$name},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-subnets.sh},{Key=Teardown,Value=true}]" --query 'Subnet.SubnetId' --output text); fi
 actual=$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$id" --query 'Subnets[0].[VpcId,CidrBlock,AvailabilityZone]' --output text)
 [[ "$actual" == "$VPC_ID"$'\t'"$cidr"$'\t'"$AZ" ]] || { echo "Subnet $id has unexpected VPC/CIDR/AZ: $actual" >&2; exit 1; }
 if [[ "$public" == yes ]]; then aws ec2 modify-subnet-attribute --region "$AWS_REGION" --subnet-id "$id" --map-public-ip-on-launch; else aws ec2 modify-subnet-attribute --region "$AWS_REGION" --subnet-id "$id" --no-map-public-ip-on-launch; fi
 printf '%s' "$id"
}
PUBLIC_SUBNET_ID=$(ensure_subnet "${PUBLIC_SUBNET_CIDR:-10.0.1.0/24}" "clf-$ENV_NAME-subnet-public-use1a" yes)
PRIVATE_SUBNET_ID=$(ensure_subnet "${PRIVATE_SUBNET_CIDR:-10.0.2.0/24}" "clf-$ENV_NAME-subnet-private-use1a" no)
echo "PUBLIC_SUBNET_ID=$PUBLIC_SUBNET_ID"; echo "PRIVATE_SUBNET_ID=$PRIVATE_SUBNET_ID"
