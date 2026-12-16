
#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Please set ENV_NAME}"
: "${VPC_ID:?Please provide the VPC ID}"
: "${IGW_ID:?Please provide the Internet Gateway ID}"
: "${SUBNET_ID:?Please provide the Public Subnet ID}"

AWS_REGION="${AWS_REGION:-us-east-1}"
RT_NAME="clf-${ENV_NAME}-rtb-public"

echo "Creating public route table: ${RT_NAME}"

RT_ID=$(aws ec2 create-route-table \
  --region "$AWS_REGION" \
  --vpc-id "$VPC_ID" \
  --tag-specifications "ResourceType=route-table,Tags=[
    {Key=Name,Value=${RT_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=network},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-public-route-table.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'RouteTable.RouteTableId' \
  --output text)

echo "Adding internet route..."

aws ec2 create-route \
  --region "$AWS_REGION" \
  --route-table-id "$RT_ID" \
  --destination-cidr-block "0.0.0.0/0" \
  --gateway-id "$IGW_ID"

echo "Associating route table with public subnet..."

ASSOCIATION_ID=$(aws ec2 associate-route-table \
  --region "$AWS_REGION" \
  --route-table-id "$RT_ID" \
  --subnet-id "$SUBNET_ID" \
  --query 'AssociationId' \
  --output text)

echo "Public route table created successfully: ${RT_ID}"
echo "Subnet association: ${ASSOCIATION_ID}"
