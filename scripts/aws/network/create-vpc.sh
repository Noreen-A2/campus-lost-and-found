#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
ENV_NAME="${ENV_NAME:-lab}"; AWS_REGION="${AWS_REGION:-us-east-1}"
VPC_CIDR="${VPC_CIDR:-10.0.0.0/16}"; VPC_NAME="clf-${ENV_NAME}-vpc"
VPC_ID=$(aws ec2 describe-vpcs --region "$AWS_REGION" --filters "Name=tag:Name,Values=$VPC_NAME" --query 'Vpcs[0].VpcId' --output text)
if [[ "$VPC_ID" == None || -z "$VPC_ID" ]]; then
 VPC_ID=$(aws ec2 create-vpc --region "$AWS_REGION" --cidr-block "$VPC_CIDR" --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=$VPC_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-vpc.sh},{Key=Teardown,Value=true}]" --query 'Vpc.VpcId' --output text)
fi
ACTUAL=$(aws ec2 describe-vpcs --region "$AWS_REGION" --vpc-ids "$VPC_ID" --query 'Vpcs[0].CidrBlock' --output text)
[[ "$ACTUAL" == "$VPC_CIDR" ]] || { echo "Existing VPC CIDR $ACTUAL != $VPC_CIDR" >&2; exit 1; }
aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'
echo "VPC_ID=$VPC_ID"
