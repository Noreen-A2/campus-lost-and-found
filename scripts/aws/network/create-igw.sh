#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
ENV_NAME="${ENV_NAME:-lab}"
# Plan v2 naming convention: clf-lab-<component>. Keep ENV_NAME=lab for this course lab.
: "${ENV_NAME:?Set ENV_NAME}"
: "${VPC_ID:?Set VPC_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"
IGW_NAME="clf-${ENV_NAME}-igw"
IGW_ID=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$IGW_NAME" --query 'InternetGateways[0].InternetGatewayId' --output text)
if [[ "$IGW_ID" == "None" || -z "$IGW_ID" ]]; then
  IGW_ID=$(aws ec2 create-internet-gateway --region "$AWS_REGION" \
    --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=$IGW_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=create-igw.sh},{Key=Teardown,Value=true}]" \
    --query 'InternetGateway.InternetGatewayId' --output text)
fi
attachments=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" --internet-gateway-ids "$IGW_ID" --query 'InternetGateways[0].Attachments[].VpcId' --output text)
if [[ -z "$attachments" || "$attachments" == "None" ]]; then
  aws ec2 attach-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
elif [[ "$attachments" != "$VPC_ID" ]]; then
  echo "Error: $IGW_ID is attached to a different VPC ($attachments)." >&2; exit 1
fi
echo "IGW_ID=$IGW_ID"
