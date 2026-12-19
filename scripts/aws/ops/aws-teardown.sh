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

# inventory VAR aws ...: fill the array VAR with the IDs the AWS call prints.
# A failed call aborts the script, so an error (expired session, missing
# permission, throttling) is never mistaken for "no resources".
inventory() {
  local name="$1" output
  shift
  if ! output="$("$@" --output text)"; then
    fail "AWS inventory call failed ($1 $2 $3); refusing to treat it as an empty list"
  fi
  mapfile -t "$name" < <(printf '%s\n' "$output" | tr '\t' '\n' | sed '/^None$/d;/^$/d')
}

# Inventory is restricted to the project's explicit teardown tag.
inventory INSTANCE_IDS aws ec2 describe-instances --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId'
inventory VOLUME_IDS aws ec2 describe-volumes --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=status,Values=creating,available,in-use" --query 'Volumes[].VolumeId'
inventory SNAPSHOT_IDS aws ec2 describe-snapshots --region "$AWS_REGION" --owner-ids self --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Snapshots[].SnapshotId'
inventory VPC_IDS aws ec2 describe-vpcs --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Vpcs[].VpcId'

if (( ${#VPC_IDS[@]} > 1 )); then
  fail "Found multiple project VPCs in $AWS_REGION; review them manually instead of guessing"
fi
VPC_ID="${VPC_IDS[0]:-}"

BUCKET_EXISTS=false
if HEAD_BUCKET_ERROR="$(aws s3api head-bucket --bucket "$BUCKET" --region "$AWS_REGION" 2>&1 >/dev/null)"; then
  BUCKET_PROJECT="$(aws s3api get-bucket-tagging --bucket "$BUCKET" --region "$AWS_REGION" --query "TagSet[?Key=='Project'].Value | [0]" --output text)" || fail "Cannot read project bucket tags"
  BUCKET_TEARDOWN="$(aws s3api get-bucket-tagging --bucket "$BUCKET" --region "$AWS_REGION" --query "TagSet[?Key=='Teardown'].Value | [0]" --output text)" || fail "Cannot read project bucket tags"
  [[ "$BUCKET_PROJECT" == "campus-lost-and-found" && "$BUCKET_TEARDOWN" == "true" ]] || fail "Refusing bucket without expected Project and Teardown tags"
  BUCKET_EXISTS=true
elif grep -qE '\(404\)|Not Found' <<< "$HEAD_BUCKET_ERROR"; then
  BUCKET_EXISTS=false
else
  fail "Cannot check project bucket $BUCKET (not a 404, so not assuming it is gone): $HEAD_BUCKET_ERROR"
fi

ENDPOINT_IDS=()
UNTAGGED_ENDPOINT_COUNT=0
if [[ -n "$VPC_ID" ]]; then
  inventory ALL_ENDPOINT_IDS aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=vpc-endpoint-state,Values=pendingAcceptance,pending,available,rejected,expired,failed" --query 'VpcEndpoints[].VpcEndpointId'
  inventory ENDPOINT_IDS aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=vpc-endpoint-state,Values=pendingAcceptance,pending,available,rejected,expired,failed" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'VpcEndpoints[].VpcEndpointId'
  UNTAGGED_ENDPOINT_COUNT=$(( ${#ALL_ENDPOINT_IDS[@]} - ${#ENDPOINT_IDS[@]} ))
fi

echo "[step] AWS teardown inventory"
echo "Account: $ACCOUNT_ID"
echo "Region: $AWS_REGION"
echo "EC2 instances: ${#INSTANCE_IDS[@]} ${INSTANCE_IDS[*]:-}"
echo "EBS volumes: ${#VOLUME_IDS[@]} ${VOLUME_IDS[*]:-}"
echo "EBS snapshots: ${#SNAPSHOT_IDS[@]} ${SNAPSHOT_IDS[*]:-}"
echo "Project VPC: ${VPC_ID:-none}"
if [[ -n "$VPC_ID" ]]; then
  inventory DRY_SG_IDS aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'SecurityGroups[].GroupId'
  inventory DRY_SUBNET_IDS aws ec2 describe-subnets --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Subnets[].SubnetId'
  inventory DRY_ROUTE_TABLE_IDS aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'RouteTables[].RouteTableId'
  inventory DRY_IGW_IDS aws ec2 describe-internet-gateways --region "$AWS_REGION" --filters "Name=attachment.vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'InternetGateways[].InternetGatewayId'
  echo "Security groups: ${#DRY_SG_IDS[@]} ${DRY_SG_IDS[*]:-}"
  echo "Subnets: ${#DRY_SUBNET_IDS[@]} ${DRY_SUBNET_IDS[*]:-}"
  echo "Route tables: ${#DRY_ROUTE_TABLE_IDS[@]} ${DRY_ROUTE_TABLE_IDS[*]:-}"
  echo "Internet gateways: ${#DRY_IGW_IDS[@]} ${DRY_IGW_IDS[*]:-}"
else
  echo "Security groups, subnets, route tables, Internet gateways: no tagged project VPC"
fi
echo "VPC endpoints (tagged): ${#ENDPOINT_IDS[@]} ${ENDPOINT_IDS[*]:-}"
if (( UNTAGGED_ENDPOINT_COUNT > 0 )); then
  echo "[warning] $UNTAGGED_ENDPOINT_COUNT VPC endpoint(s) in the project VPC lack the project teardown tags; they are never deleted and will block VPC deletion"
fi
echo "Project S3 bucket: $BUCKET (exists=$BUCKET_EXISTS)"
if [[ "$MODE" == "--dry-run" ]]; then
  echo "[ok] dry run only; no AWS resources were changed"
  echo "Review the inventory, save any required final backup/evidence, then coordinate execution with Noreen."
  echo "To execute: bash scripts/aws/ops/aws-teardown.sh --execute"
  exit 0
fi

if (( UNTAGGED_ENDPOINT_COUNT > 0 )); then
  fail "Untagged VPC endpoints found in $VPC_ID; remove or tag them manually first. Nothing was deleted"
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
inventory VOLUME_IDS aws ec2 describe-volumes --region "$AWS_REGION" --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" "Name=status,Values=creating,available,in-use" --query 'Volumes[].VolumeId'
for volume_id in "${VOLUME_IDS[@]}"; do
  state="$(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$volume_id" --query 'Volumes[0].State' --output text)"
  [[ "$state" == "available" ]] || fail "Volume $volume_id is '$state', not available; refusing to detach/delete it"
  echo "[step] deleting tagged EBS volume $volume_id"
  aws ec2 delete-volume --region "$AWS_REGION" --volume-id "$volume_id"
  aws ec2 wait volume-deleted --region "$AWS_REGION" --volume-ids "$volume_id"
done
echo "[ok] tagged available EBS volumes deleted"

inventory SNAPSHOT_IDS aws ec2 describe-snapshots --region "$AWS_REGION" --owner-ids self --filters "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Snapshots[].SnapshotId'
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
  if (( ${#ENDPOINT_IDS[@]} > 0 )); then
    echo "[step] deleting tagged VPC endpoints ${ENDPOINT_IDS[*]}"
    aws ec2 delete-vpc-endpoints --region "$AWS_REGION" --vpc-endpoint-ids "${ENDPOINT_IDS[@]}" >/dev/null
    for _ in $(seq 1 30); do
      remaining="$(aws ec2 describe-vpc-endpoints --region "$AWS_REGION" --vpc-endpoint-ids "${ENDPOINT_IDS[@]}" --query 'length(VpcEndpoints[?State!=`deleted`])' --output text 2>/dev/null || echo 0)"
      [[ "$remaining" == "0" ]] && break
      sleep 2
    done
  fi

  inventory SG_IDS aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'SecurityGroups[].GroupId'
  for sg_id in "${SG_IDS[@]}"; do
    echo "[step] deleting tagged security group $sg_id"
    aws ec2 delete-security-group --region "$AWS_REGION" --group-id "$sg_id"
  done

  inventory ROUTE_TABLE_IDS aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'RouteTables[].RouteTableId'
  for route_table_id in "${ROUTE_TABLE_IDS[@]}"; do
    inventory ASSOCIATION_IDS aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$route_table_id" --query 'RouteTables[0].Associations[?Main!=`true`].RouteTableAssociationId'
    for association_id in "${ASSOCIATION_IDS[@]}"; do
      aws ec2 disassociate-route-table --region "$AWS_REGION" --association-id "$association_id"
    done
    echo "[step] deleting tagged route table $route_table_id"
    aws ec2 delete-route-table --region "$AWS_REGION" --route-table-id "$route_table_id"
  done

  inventory IGW_IDS aws ec2 describe-internet-gateways --region "$AWS_REGION" --filters "Name=attachment.vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'InternetGateways[].InternetGatewayId'
  for igw_id in "${IGW_IDS[@]}"; do
    echo "[step] detaching and deleting tagged internet gateway $igw_id"
    aws ec2 detach-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$igw_id" --vpc-id "$VPC_ID"
    aws ec2 delete-internet-gateway --region "$AWS_REGION" --internet-gateway-id "$igw_id"
  done

  inventory SUBNET_IDS aws ec2 describe-subnets --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=campus-lost-and-found" "Name=tag:Teardown,Values=true" --query 'Subnets[].SubnetId'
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
VERIFY_ATTEMPTS="${TEARDOWN_VERIFY_ATTEMPTS:-6}"
REMAINING_COUNT=-1
for attempt in $(seq 1 "$VERIFY_ATTEMPTS"); do
  REMAINING_RESOURCES="$(aws resourcegroupstaggingapi get-resources --region "$AWS_REGION" --tag-filters Key=Project,Values=campus-lost-and-found --output json)" ||
    fail "Tag verification call failed; teardown is NOT confirmed"
  REMAINING_COUNT="$(jq '.ResourceTagMappingList | length' <<< "$REMAINING_RESOURCES")"
  [[ "$REMAINING_COUNT" =~ ^[0-9]+$ ]] || fail "Could not read the tag verification result; teardown is NOT confirmed"
  (( REMAINING_COUNT == 0 )) && break
  if (( attempt < VERIFY_ATTEMPTS )); then
    echo "[info] $REMAINING_COUNT tagged resource(s) still listed (attempt $attempt/$VERIFY_ATTEMPTS); the tagging API can lag after deletes, retrying in 10 s"
    sleep 10
  fi
done

if (( REMAINING_COUNT > 0 )); then
  echo "[error] $REMAINING_COUNT resource(s) remain tagged Project=campus-lost-and-found:" >&2
  jq -r '.ResourceTagMappingList[] | "  \(.ResourceARN)"' <<< "$REMAINING_RESOURCES" >&2
  echo "[error] AWS teardown is NOT complete. Review the resources above, then re-run this script." >&2
  exit 1
fi

echo "[ok] no resources remain tagged Project=campus-lost-and-found"
echo
echo "[ok] AWS teardown completed and verified"
echo "Shared IAM roles and DNS records were not modified."
