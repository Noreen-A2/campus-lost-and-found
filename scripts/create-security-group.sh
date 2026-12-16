
#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Please set ENV_NAME}"
: "${VPC_ID:?Please provide the VPC ID}"
: "${TEAM_CIDR:?Please provide the team's public IP in /32 format}"

AWS_REGION="${AWS_REGION:-us-east-1}"
SG_NAME="clf-${ENV_NAME}-sg-web"

echo "Creating Security Group: ${SG_NAME}"

SG_ID=$(aws ec2 create-security-group \
  --region "$AWS_REGION" \
  --group-name "$SG_NAME" \
  --description "Web security group for Campus Lost and Found" \
  --vpc-id "$VPC_ID" \
  --query 'GroupId' \
  --output text)

aws ec2 create-tags \
  --region "$AWS_REGION" \
  --resources "$SG_ID" \
  --tags \
    Key=Name,Value="$SG_NAME" \
    Key=Project,Value=campus-lost-and-found \
    Key=Course,Value=CSE363 \
    Key=Environment,Value="$ENV_NAME" \
    Key=Component,Value=network \
    Key=Owner,Value=jana \
    Key=ManagedBy,Value=script:create-security-group.sh \
    Key=Teardown,Value=true

echo "Allowing HTTP traffic on port 80..."
aws ec2 authorize-security-group-ingress \
  --region "$AWS_REGION" \
  --group-id "$SG_ID" \
  --protocol tcp \
  --port 80 \
  --cidr 0.0.0.0/0

echo "Allowing SSH only from the team IP..."
aws ec2 authorize-security-group-ingress \
  --region "$AWS_REGION" \
  --group-id "$SG_ID" \
  --protocol tcp \
  --port 22 \
  --cidr "$TEAM_CIDR"

echo "Port 5432 is intentionally NOT allowed from the internet."

echo "Security Group created successfully: ${SG_ID}"
