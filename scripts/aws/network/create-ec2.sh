#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
ENV_NAME="${ENV_NAME:-lab}"
# Plan v2 naming convention: clf-lab-<component>. Keep ENV_NAME=lab for this course lab.
: "${ENV_NAME:?Set ENV_NAME}"
SUBNET_ID="${SUBNET_ID:-${PUBLIC_SUBNET_ID:-}}"
: "${SUBNET_ID:?Set PUBLIC_SUBNET_ID (or SUBNET_ID) to the public subnet ID}"
: "${SG_ID:?Set SG_ID}"
: "${KEY_NAME:?Set KEY_NAME to an existing EC2 key pair}"
AWS_REGION="${AWS_REGION:-us-east-1}"
AVAILABILITY_ZONE="${AVAILABILITY_ZONE:-us-east-1a}"
INSTANCE_NAME="clf-${ENV_NAME}-ec2-app"

INSTANCE_ID=$(aws ec2 describe-instances --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$INSTANCE_NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
if [[ -z "$INSTANCE_ID" || "$INSTANCE_ID" == "None" ]]; then
  AMI_ID=$(aws ssm get-parameter --region "$AWS_REGION" --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id --query Parameter.Value --output text)
  INSTANCE_ID=$(aws ec2 run-instances --region "$AWS_REGION" --image-id "$AMI_ID" --instance-type t3.micro --key-name "$KEY_NAME" \
    --subnet-id "$SUBNET_ID" --security-group-ids "$SG_ID" --iam-instance-profile Name=LabInstanceProfile \
    --placement "AvailabilityZone=$AVAILABILITY_ZONE" --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=2" \
    --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":16,"VolumeType":"gp3","Encrypted":true,"DeleteOnTermination":true}}]' \
    --associate-public-ip-address \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$INSTANCE_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=create-ec2.sh},{Key=Teardown,Value=true}]" \
    "ResourceType=volume,Tags=[{Key=Name,Value=clf-${ENV_NAME}-ebs-root},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Author,Value=jana},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=create-ec2.sh},{Key=Teardown,Value=true}]" \
    --query 'Instances[0].InstanceId' --output text)
  echo "Launched EC2 instance: $INSTANCE_ID"
else
  [[ "$INSTANCE_ID" != *$'\t'* ]] || { echo "Error: multiple instances tagged $INSTANCE_NAME; resolve manually." >&2; exit 1; }
  echo "Found existing EC2 instance: $INSTANCE_ID; validating configuration before reuse."
fi
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$INSTANCE_ID"
INSTANCE_JSON=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0]' --output json)
python3 -c 'import json,sys; x=json.loads(sys.argv[1]); subnet,sg,az=sys.argv[2:5]; assert x.get("SubnetId")==subnet, f"Instance subnet {x.get(chr(83)+chr(117)+chr(98)+chr(110)+chr(101)+chr(116)+chr(73)+chr(100))} != requested {subnet}"; assert x.get("InstanceType")=="t3.micro", "Unexpected instance type"; assert x.get("Placement",{}).get("AvailabilityZone")==az, "Unexpected AZ"; assert sg in [g["GroupId"] for g in x.get("SecurityGroups",[])], "Requested security group is not attached"; assert x.get("MetadataOptions",{}).get("HttpTokens")=="required", "IMDSv2 is not required"; assert x.get("MetadataOptions",{}).get("HttpPutResponseHopLimit")==2, "IMDS hop limit is not 2"; assert x.get("IamInstanceProfile",{}).get("Arn","").endswith("/LabInstanceProfile"), "LabInstanceProfile is not attached"; assert any(m.get("DeviceName") in ("/dev/sda1","/dev/xvda") for m in x.get("BlockDeviceMappings",[])), "Root EBS mapping not found"' "$INSTANCE_JSON" "$SUBNET_ID" "$SG_ID" "$AVAILABILITY_ZONE"
AMI_ID_EXISTING=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].ImageId' --output text)
AMI_NAME=$(aws ec2 describe-images --region "$AWS_REGION" --image-ids "$AMI_ID_EXISTING" --query 'Images[0].Name' --output text)
[[ "$AMI_NAME" == *"ubuntu-noble-24.04"* ]] || { echo "Error: instance AMI is not identified as Ubuntu 24.04 LTS: $AMI_NAME" >&2; exit 1; }
ROOT_VOLUME_ID=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query "Reservations[0].Instances[0].BlockDeviceMappings[?DeviceName=='/dev/sda1' || DeviceName=='/dev/xvda'].Ebs.VolumeId | [0]" --output text)
VOLUME_DETAILS=$(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$ROOT_VOLUME_ID" --query 'Volumes[0].[Size,VolumeType,Encrypted]' --output text)
[[ "$VOLUME_DETAILS" == $'16\tgp3\tTrue' ]] || { echo "Error: root volume must be encrypted 16 GB gp3; found: $VOLUME_DETAILS" >&2; exit 1; }
read -r INSTANCE_ID_OUT AZ_OUT PUBLIC_IP_OUT <<< "$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].[InstanceId,Placement.AvailabilityZone,PublicIpAddress]' --output text)"
echo "INSTANCE_ID=$INSTANCE_ID_OUT"
echo "AVAILABILITY_ZONE=$AZ_OUT"
echo "PUBLIC_IP=$PUBLIC_IP_OUT"
echo "ROOT_VOLUME_ID=$ROOT_VOLUME_ID"
echo "Validated: Ubuntu 24.04 AMI selection on launch, t3.micro, encrypted 16 GB gp3 root, LabInstanceProfile, IMDSv2 required (hop limit 2)."
echo "No 5 GB data volume is created by this script; data-volume setup belongs to Nour."
