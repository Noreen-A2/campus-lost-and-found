#!/usr/bin/env bash
set -euo pipefail
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"
PUBLIC_AZ="${PUBLIC_AZ:-us-east-1a}"
PRIVATE_AZ="${PRIVATE_AZ:-us-east-1a}"

ensure_subnet() {
  local cidr="$1" name="$2" az="$3"
  local id
  id=$(aws ec2 describe-subnets --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=cidr-block,Values=$cidr" \
    --query 'Subnets[0].SubnetId' --output text)
  if [[ "$id" == "None" || -z "$id" ]]; then
    id=$(aws ec2 create-subnet --region "$AWS_REGION" --vpc-id "$VPC_ID" \
      --cidr-block "$cidr" --availability-zone "$az" \
      --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=$name},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-subnets.sh},{Key=Teardown,Value=true}]" \
      --query 'Subnet.SubnetId' --output text)
    echo "Created $name: $id" >&2
  else
    echo "Reusing $name: $id" >&2
  fi
  printf '%s' "$id"
}

PUBLIC_SUBNET_ID=$(ensure_subnet "10.20.1.0/24" "clf-${ENV_NAME}-subnet-public-use1a" "$PUBLIC_AZ")
PRIVATE_SUBNET_ID=$(ensure_subnet "10.20.2.0/24" "clf-${ENV_NAME}-subnet-private-use1a" "$PRIVATE_AZ")
aws ec2 modify-subnet-attribute --region "$AWS_REGION" --subnet-id "$PUBLIC_SUBNET_ID" --map-public-ip-on-launch
aws ec2 modify-subnet-attribute --region "$AWS_REGION" --subnet-id "$PRIVATE_SUBNET_ID" --no-map-public-ip-on-launch
echo "PUBLIC_SUBNET_ID=$PUBLIC_SUBNET_ID"
echo "PRIVATE_SUBNET_ID=$PRIVATE_SUBNET_ID"
echo "Private subnet is created but intentionally unused in the MVP."
