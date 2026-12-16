#!/usr/bin/env bash
set -euo pipefail
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"
IGW_NAME="clf-${ENV_NAME}-igw"
IGW_ID=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$IGW_NAME" \
  --query 'InternetGateways[0].InternetGatewayId' --output text)
if [[ "$IGW_ID" == "None" || -z "$IGW_ID" ]]; then
  IGW_ID=$(aws ec2 create-internet-gateway --region "$AWS_REGION" \
    --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=$IGW_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-igw.sh},{Key=Teardown,Value=true}]" \
    --query 'InternetGateway.InternetGatewayId' --output text)
fi
ATTACHED_VPC=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" --internet-gateway-ids "$IGW_ID" --query 'InternetGateways[0].Attachments[0].VpcId' --output text)
if [[ "$ATTACHED_VPC" == "None" || -z "$ATTACHED_VPC" ]]; then
  aws ec2 attach-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
elif [[ "$ATTACHED_VPC" != "$VPC_ID" ]]; then
  echo "Error: $IGW_ID is already attached to another VPC ($ATTACHED_VPC)." >&2; exit 1
fi
echo "IGW_ID=$IGW_ID"
