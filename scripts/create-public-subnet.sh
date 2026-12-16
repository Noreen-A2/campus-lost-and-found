
#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Please set ENV_NAME}"
: "${VPC_ID:?Please provide the VPC ID}"

AWS_REGION="${AWS_REGION:-us-east-1}"
SUBNET_CIDR="10.20.1.0/24"
AVAILABILITY_ZONE="us-east-1a"
SUBNET_NAME="clf-${ENV_NAME}-subnet-public-us-east-1a"

echo "Creating public subnet: ${SUBNET_NAME}"

SUBNET_ID=$(aws ec2 create-subnet \
  --region "$AWS_REGION" \
  --vpc-id "$VPC_ID" \
  --cidr-block "$SUBNET_CIDR" \
  --availability-zone "$AVAILABILITY_ZONE" \
  --tag-specifications "ResourceType=subnet,Tags=[
    {Key=Name,Value=${SUBNET_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=network},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-public-subnet.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'Subnet.SubnetId' \
  --output text)

echo "Enabling auto-assign public IPv4..."

aws ec2 modify-subnet-attribute \
  --region "$AWS_REGION" \
  --subnet-id "$SUBNET_ID" \
  --map-public-ip-on-launch

echo "Public subnet created successfully: ${SUBNET_ID}"
echo "Auto-assign public IPv4 enabled."
