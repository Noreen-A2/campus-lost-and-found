#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
ENV_NAME="${ENV_NAME:-lab}"
# Plan v2 naming convention: clf-lab-<component>. Keep ENV_NAME=lab for this course lab.
: "${ENV_NAME:?Set ENV_NAME (for example: shared or dev-jana)}"
AWS_REGION="${AWS_REGION:-us-east-1}"
VPC_CIDR="10.0.0.0/16"
VPC_NAME="clf-${ENV_NAME}-vpc"

matches=$(aws ec2 describe-vpcs --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$VPC_NAME" --query 'Vpcs[].VpcId' --output text)
if [[ -n "$matches" && "$matches" != "None" ]]; then
  read -r -a ids <<< "$matches"
  [[ ${#ids[@]} -eq 1 ]] || { echo "Error: multiple VPCs tagged $VPC_NAME; resolve manually." >&2; exit 1; }
  VPC_ID="${ids[0]}"
  actual_cidr=$(aws ec2 describe-vpcs --region "$AWS_REGION" --vpc-ids "$VPC_ID" --query 'Vpcs[0].CidrBlock' --output text)
  [[ "$actual_cidr" == "$VPC_CIDR" ]] || { echo "Error: existing VPC $VPC_ID has CIDR $actual_cidr, expected $VPC_CIDR." >&2; exit 1; }
  echo "Reusing VPC: $VPC_ID"
else
  VPC_ID=$(aws ec2 create-vpc --region "$AWS_REGION" --cidr-block "$VPC_CIDR" \
    --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=$VPC_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=create-vpc.sh},{Key=Teardown,Value=true}]" \
    --query 'Vpc.VpcId' --output text)
  echo "Created VPC: $VPC_ID"
fi
aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region "$AWS_REGION" --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'
echo "VPC_ID=$VPC_ID"
