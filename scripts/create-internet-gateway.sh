
#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Please set ENV_NAME}"
: "${VPC_ID:?Please provide the VPC ID}"

AWS_REGION="${AWS_REGION:-us-east-1}"
IGW_NAME="clf-${ENV_NAME}-igw"

echo "Creating Internet Gateway: ${IGW_NAME}"

IGW_ID=$(aws ec2 create-internet-gateway \
  --region "$AWS_REGION" \
  --tag-specifications "ResourceType=internet-gateway,Tags=[
    {Key=Name,Value=${IGW_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=network},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-internet-gateway.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'InternetGateway.InternetGatewayId' \
  --output text)

aws ec2 attach-internet-gateway \
  --region "$AWS_REGION" \
  --internet-gateway-id "$IGW_ID" \
  --vpc-id "$VPC_ID"

echo "Internet Gateway attached successfully: ${IGW_ID}"
