
#!/usr/bin/env bash
set -euo pipefail

# Required environment name: shared or dev-jana, for example.
: "${ENV_NAME:?Please set ENV_NAME before running this script}"

AWS_REGION="${AWS_REGION:-us-east-1}"
VPC_CIDR="10.20.0.0/16"
VPC_NAME="clf-${ENV_NAME}-vpc"

echo "Creating VPC: ${VPC_NAME}"

VPC_ID=$(aws ec2 create-vpc \
  --region "$AWS_REGION" \
  --cidr-block "$VPC_CIDR" \
  --tag-specifications "ResourceType=vpc,Tags=[
    {Key=Name,Value=${VPC_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=network},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-vpc.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'Vpc.VpcId' \
  --output text)

aws ec2 modify-vpc-attribute \
  --region "$AWS_REGION" \
  --vpc-id "$VPC_ID" \
  --enable-dns-support '{"Value":true}'

aws ec2 modify-vpc-attribute \
  --region "$AWS_REGION" \
  --vpc-id "$VPC_ID" \
  --enable-dns-hostnames '{"Value":true}'

echo "VPC created successfully: $VPC_ID"
