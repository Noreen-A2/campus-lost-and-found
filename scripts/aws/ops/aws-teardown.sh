#!/usr/bin/env bash
set -Eeuo pipefail

# Purpose: safely tear down only tagged Campus Lost and Found AWS resources.
# Required infra.env: AWS_REGION; S3_BUCKET_NAME is checked against the account-specific project bucket.
# Usage: bash scripts/aws/ops/aws-teardown.sh [--dry-run|--execute]
# Default: --dry-run. Execution requires an account-specific typed confirmation.
# Safety: never targets resources without Project=campus-lost-and-found and Teardown=true tags.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/infra.env"
fail() { echo "[error] $*" >&2; exit 1; }

[[ -f "$CONFIG_FILE" ]] || fail "infra.env not found; copy infra.env.example first"
# shellcheck disable=SC1090
source "$CONFIG_FILE"
: "${AWS_REGION:=us-east-1}"
: "${PROJECT:=clf}"
: "${ENV_NAME:=lab}"
command -v aws >/dev/null 2>&1 || fail "AWS CLI is required"
command -v jq >/dev/null 2>&1 || fail "jq is required"

MODE="--dry-run"
if [[ $# -gt 1 ]]; then fail "Usage: bash $0 [--dry-run|--execute]"; fi
if [[ $# -eq 1 ]]; then
  case "$1" in
    --dry-run|--execute) MODE="$1" ;;
    *) fail "Usage: bash $0 [--dry-run|--execute]" ;;
  esac
fi

ACCOUNT_ID="$(aws sts get-caller-identity --region "$AWS_REGION" --query Account --output text)"
[[ "$ACCOUNT_ID" =~ ^[0-9]{12}$ ]] || fail "Could not determine the active AWS account"
EXPECTED_BUCKET="${PROJECT}-${ENV_NAME}-photos-${ACCOUNT_ID}"
if [[ -n "${S3_BUCKET_NAME:-}" && "$S3_BUCKET_NAME" != "$EXPECTED_BUCKET" ]]; then
  fail "S3_BUCKET_NAME does not match this account's expected project bucket ($EXPECTED_BUCKET)"
fi
BUCKET="$EXPECTED_BUCKET"

list_ids() {
  local output
  output="$("$@" --output text)"
  [[ -n "$output" && "$output" != "None" ]] || return 0
  printf '%s\n' "$output" | tr '\t' '\n' | sed '/^None$/d;/^$/d'
}

# Inventory is restricted to the project's explicit teardown tag.
mapfile -t INSTANCE_IDS < <(list_ids aws ec2 describe-instances --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId')
mapfile -t VOLUME_IDS < <(list_ids aws ec2 describe-volumes --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=status,Values=creating,available,in-use" --query 'Volumes[].VolumeId')
mapfile -t SNAPSHOT_IDS < <(list_ids aws ec2 describe-snapshots --region "$AWS_REGION" --owner-ids self --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Snapshots[].SnapshotId')
mapfile -t VPC_IDS < <(list_ids aws ec2 describe-vpcs --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Vpcs[].VpcId')

if (( ${#VPC_IDS[@]} > 1 )); then
  fail "Found multiple project VPCs in $AWS_REGION; review them manually instead of guessing"
fi
VPC_ID="${VPC_IDS[0]:-}"

BUCKET_EXISTS=false
if aws s3api head-bucket --bucket "$BUCKET" --region "$AWS_REGION" >/dev/null 2>&1; then
  BUCKET_PROJECT="$(aws s3api get-bucket-tagging --bucket "$BUCKET" --region "$AWS_REGION" --query "TagSet[?Key=='Project'].Value | [0]" --output text)" || fail "Cannot read project bucket tags"
  BUCKET_TEARDOWN="$(aws s3api get-bucket-tagging --bucket "$BUCKET" --region "$AWS_REGION" --query "TagSet[?Key=='Teardown'].Value | [0]" --output text)" || fail "Cannot read project bucket tags"
  [[ "$BUCKET_PROJECT" == "campus-lost-and-found" && "$BUCKET_TEARDOWN" == "true" ]] || fail "Refusing bucket without expected Project and Teardown tags"
  BUCKET_EXISTS=true
fi

echo "[step] AWS teardown inventory"
echo "Account: $ACCOUNT_ID"
echo "Region: $AWS_REGION"
echo "EC2 instances: ${#INSTANCE_IDS[@]} ${INSTANCE_IDS[*]:-}"
echo "EBS volumes: ${#VOLUME_IDS[@]} ${VOLUME_IDS[*]:-}"
echo "EBS snapshots: ${#SNAPSHOT_IDS[@]} ${SNAPSHOT_IDS[*]:-}"
echo "Project VPC: ${VPC_ID:-none}"
if [[ -n "$VPC_ID" ]]; then
  mapfile -t DRY_SG_IDS < <(list_ids aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'SecurityGroups[].GroupId')
  mapfile -t DRY_SUBNET_IDS < <(list_ids aws ec2 describe-subnets --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Subnets[].SubnetId')
  mapfile -t DRY_ROUTE_TABLE_IDS < <(list_ids aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'RouteTables[].RouteTableId')
  mapfile -t DRY_IGW_IDS < <(list_ids aws ec2 describe-internet-gateways --region "$AWS_REGION" --filters "Name=attachment.vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'InternetGateways[].InternetGatewayId')
  echo "Security groups: ${#DRY_SG_IDS[@]} ${DRY_SG_IDS[*]:-}"
  echo "Subnets: ${#DRY_SUBNET_IDS[@]} ${DRY_SUBNET_IDS[*]:-}"
  echo "Route tables: ${#DRY_ROUTE_TABLE_IDS[@]} ${DRY_ROUTE_TABLE_IDS[*]:-}"
  echo "Internet gateways: ${#DRY_IGW_IDS[@]} ${DRY_IGW_IDS[*]:-}"
else
  echo "Security groups, subnets, route tables, Internet gateways: no tagged project VPC"
fi
echo "Project S3 bucket: $BUCKET (exists=$BUCKET_EXISTS)"
if [[ "$MODE" == "--dry-run" ]]; then
  echo "[ok] dry run only; no AWS resources were changed"
  echo "Review the inventory, save any required final backup/evidence, then coordinate execution with Noreen."
  echo "To execute: bash scripts/aws/ops/aws-teardown.sh --execute"
  exit 0
fi

echo
echo "[warning] This permanently deletes the listed project EC2/EBS/S3/VPC resources and every S3 object version."
echo "It does not delete shared IAM roles or resources without the explicit project teardown tags."
read -r -p "Type DELETE campus-lost-and-found $ACCOUNT_ID to continue: " CONFIRMATION
[[ "$CONFIRMATION" == "DELETE campus-lost-and-found $ACCOUNT_ID" ]] || fail "Confirmation did not match; nothing was deleted"

if (( ${#INSTANCE_IDS[@]} > 0 )); then
  echo "[step] terminating tagged project EC2 instances"
  aws ec2 terminate-instances --region "$AWS_REGION" --instance-ids "${INSTANCE_IDS[@]}" >/dev/null
  aws ec2 wait instance-terminated --region "$AWS_REGION" --instance-ids "${INSTANCE_IDS[@]}"
  echo "[ok] project EC2 instances terminated"
fi

echo "[step] refreshing EBS volume inventory after instance termination"
mapfile -t VOLUME_IDS < <(list_ids aws ec2 describe-volumes --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=status,Values=creating,available,in-use" --query 'Volumes[].VolumeId')
for volume_id in "${VOLUME_IDS[@]}"; do
  state="$(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$volume_id" --query 'Volumes[0].State' --output text)"
  [[ "$state" == "available" ]] || fail "Volume $volume_id is '$state', not available; refusing to detach/delete it"
  echo "[step] deleting tagged EBS volume $volume_id"
  aws ec2 delete-volume --region "$AWS_REGION" --volume-id "$volume_id"
  aws ec2 wait volume-deleted --region "$AWS_REGION" --volume-ids "$volume_id"
done
echo "[ok] tagged available EBS volumes deleted"

mapfile -t SNAPSHOT_IDS < <(list_ids aws ec2 describe-snapshots --region "$AWS_REGION" --owner-ids self --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Snapshots[].SnapshotId')
for snapshot_id in "${SNAPSHOT_IDS[@]}"; do
  echo "[step] deleting tagged EBS snapshot $snapshot_id"
  aws ec2 delete-snapshot --region "$AWS_REGION" --snapshot-id "$snapshot_id"
done
echo "[ok] tagged EBS snapshots deleted"

if [[ "$BUCKET_EXISTS" == true ]]; then
  echo "[step] deleting every S3 object version and delete marker from $BUCKET"
  DELETE_FILE="$(mktemp)"
  trap 'rm -f "$DELETE_FILE"' EXIT
  while true; do
    VERSIONS="$(aws s3api list-object-versions --bucket "$BUCKET" --region "$AWS_REGION" --output json)"
    jq -c '{Objects: ([.Versions[]?, .DeleteMarkers[]?] | map({Key: .Key, VersionId: .VersionId}) | .[:1000]), Quiet: true}' <<< "$VERSIONS" > "$DELETE_FILE"
    OBJECT_COUNT="$(jq '.Objects | length' "$DELETE_FILE")"
    (( OBJECT_COUNT > 0 )) || break
    DELETE_RESULT="$(aws s3api delete-objects --bucket "$BUCKET" --region "$AWS_REGION" --delete "file://$DELETE_FILE" --output json)"
    ERROR_COUNT="$(jq '.Errors // [] | length' <<< "$DELETE_RESULT")"
    if (( ERROR_COUNT > 0 )); then
      jq -r '.Errors[] | "[error] S3 delete failed: key=\(.Key) version=\(.VersionId) code=\(.Code) message=\(.Message)"' <<< "$DELETE_RESULT" >&2
      fail "S3 returned $ERROR_COUNT object deletion error(s); stopping teardown"
    fi
  done
  rm -f "$DELETE_FILE"
  trap - EXIT
  echo "[step] deleting now-empty project S3 bucket"
  aws s3api delete-bucket --bucket "$BUCKET" --region "$AWS_REGION"
  echo "[ok] all S3 versions/delete markers and the project bucket deleted"
else
  echo "[step] project S3 bucket does not exist; skipping"
fi

if [[ -n "$VPC_ID" ]]; then
  mapfile -t ENDPOINT_IDS < <(list_ids aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query 'VpcEndpoints[].VpcEndpointId')
  if (( ${#ENDPOINT_IDS[@]} > 0 )); then
    echo "[step] deleting VPC endpoints"
    aws ec2 delete-vpc-endpoints --region "$AWS_REGION" --vpc-endpoint-ids "${ENDPOINT_IDS[@]}" >/dev/null
    for _ in $(seq 1 30); do
      remaining="$(aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query 'length(VpcEndpoints[?State!=`deleted`])' --output text)"
      [[ "$remaining" == "0" ]] && break
      sleep 2
    done
  fi

  mapfile -t SG_IDS < <(list_ids aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'SecurityGroups[].GroupId')
  for sg_id in "${SG_IDS[@]}"; do
    echo "[step] deleting tagged security group $sg_id"
    aws ec2 delete-security-group --region "$AWS_REGION" --group-id "$sg_id"
  done

  mapfile -t ROUTE_TABLE_IDS < <(list_ids aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'RouteTables[].RouteTableId')
  for route_table_id in "${ROUTE_TABLE_IDS[@]}"; do
    mapfile -t ASSOCIATION_IDS < <(list_ids aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$route_table_id" --query 'RouteTables[0].Associations[?Main!=`true`].RouteTableAssociationId')
    for association_id in "${ASSOCIATION_IDS[@]}"; do
      aws ec2 disassociate-route-table --region "$AWS_REGION" --association-id "$association_id"
    done
    echo "[step] deleting tagged route table $route_table_id"
    aws ec2 delete-route-table --region "$AWS_REGION" --route-table-id "$route_table_id"
  done

  mapfile -t IGW_IDS < <(list_ids aws ec2 describe-internet-gateways --region "$AWS_REGION" --filters "Name=attachment.vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'InternetGateways[].InternetGatewayId')
  for igw_id in "${IGW_IDS[@]}"; do
    echo "[step] detaching and deleting tagged internet gateway $igw_id"
    aws ec2 detach-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$igw_id" --vpc-id "$VPC_ID"
    aws ec2 delete-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$igw_id"
  done

  mapfile -t SUBNET_IDS < <(list_ids aws ec2 describe-subnets --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Subnets[].SubnetId')
  for subnet_id in "${SUBNET_IDS[@]}"; do
    echo "[step] deleting tagged subnet $subnet_id"
    aws ec2 delete-subnet --region "$AWS_REGION" --subnet-id "$subnet_id"
  done

  echo "[step] deleting project VPC $VPC_ID"
  aws ec2 delete-vpc --region "$AWS_REGION" --vpc-id "$VPC_ID"
  echo "[ok] project VPC deleted"
else
  echo "[step] no tagged project VPC found; skipping network teardown"
fi

echo
echo "[step] verifying remaining resources with the project tag"
REMAINING_RESOURCES="$(aws resourcegroupstaggingapi get-resources --region "$AWS_REGION" --tag-filters Key=Project,Values=campus-lost-and-found --output json)"
REMAINING_COUNT="$(jq '.ResourceTagMappingList | length' <<< "$REMAINING_RESOURCES")"
if (( REMAINING_COUNT == 0 )); then
  echo "[ok] no resources remain tagged Project=campus-lost-and-found"
else
  echo "[warning] $REMAINING_COUNT resource(s) remain tagged Project=campus-lost-and-found:"
  jq -r '.ResourceTagMappingList[] | "  \(.ResourceARN)"' <<< "$REMAINING_RESOURCES"
fi

echo
echo "[ok] AWS teardown commands completed"
echo "Shared IAM roles and DNS records were not modified."
