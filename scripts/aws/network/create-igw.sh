#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"; ENV_NAME="${ENV_NAME:-lab}"; AWS_REGION="${AWS_REGION:-us-east-1}"; NAME="clf-$ENV_NAME-igw"
IGW_ID=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" --filters "Name=tag:Name,Values=$NAME" --query 'InternetGateways[0].InternetGatewayId' --output text)
if [[ "$IGW_ID" == None || -z "$IGW_ID" ]]; then IGW_ID=$(aws ec2 create-internet-gateway --region "$AWS_REGION" --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=$NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=network},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-igw.sh},{Key=Teardown,Value=true}]" --query 'InternetGateway.InternetGatewayId' --output text); fi
ATTACHED=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" --internet-gateway-ids "$IGW_ID" --query 'InternetGateways[0].Attachments[0].VpcId' --output text)
if [[ "$ATTACHED" == None || -z "$ATTACHED" ]]; then aws ec2 attach-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"; elif [[ "$ATTACHED" != "$VPC_ID" ]]; then echo "IGW attached to another VPC: $ATTACHED" >&2; exit 1; fi
echo "IGW_ID=$IGW_ID"
