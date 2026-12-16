#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Set ENV_NAME (for example: shared or dev-jana)}"
AWS_REGION="${AWS_REGION:-us-east-1}"
VPC_CIDR="10.20.0.0/16"
VPC_NAME="clf-${ENV_NAME}-vpc"

VPC_ID=$(aws ec2 describe-vpcs --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$VPC_NAME" "Name=cidr,Values=$VPC_CIDR" \
  --query 'Vpcs[0].VpcId' --output text)

if [[ "$VPC_ID" == "None" || -z "$VPC_ID" ]]; then
  VPC_ID=$(aws ec2 create-vpc --region "$AWS_REGION" --cidr-block "$VPC_CIDR" \
    --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=$VPC_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-vpc.sh},{Key=Teardown,Value=true}]" \
    --query 'Vpc.VpcId' --output text)
  echo "Created VPC: $VPC_ID"
else
  echo "Reusing existing VPC: $VPC_ID"
fi

aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'
echo "VPC_ID=$VPC_ID"
