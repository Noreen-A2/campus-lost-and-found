#!/usr/bin/env bash
set -euo pipefail
: "${ENV_NAME:?Set ENV_NAME}"
: "${SUBNET_ID:?Set SUBNET_ID to the public subnet ID}"
: "${SG_ID:?Set SG_ID}"
: "${KEY_NAME:?Set KEY_NAME to an existing EC2 key pair}"
AWS_REGION="${AWS_REGION:-us-east-1}"
AVAILABILITY_ZONE="${AVAILABILITY_ZONE:-us-east-1a}"
INSTANCE_NAME="clf-${ENV_NAME}-ec2-app"

INSTANCE_ID=$(aws ec2 describe-instances --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=$INSTANCE_NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
if [[ "$INSTANCE_ID" == "None" || -z "$INSTANCE_ID" ]]; then
  AMI_ID=$(aws ssm get-parameter --region "$AWS_REGION" \
    --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id \
    --query Parameter.Value --output text)
  INSTANCE_ID=$(aws ec2 run-instances --region "$AWS_REGION" --image-id "$AMI_ID" \
    --instance-type t3.micro --key-name "$KEY_NAME" --subnet-id "$SUBNET_ID" \
    --security-group-ids "$SG_ID" --iam-instance-profile Name=LabInstanceProfile \
    --placement "AvailabilityZone=$AVAILABILITY_ZONE" \
    --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=2" \
    --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":16,"VolumeType":"gp3","Encrypted":true,"DeleteOnTermination":true}}]' \
    --associate-public-ip-address \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$INSTANCE_NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-ec2.sh},{Key=Teardown,Value=true}]" \
    "ResourceType=volume,Tags=[{Key=Name,Value=clf-${ENV_NAME}-ebs-root},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Owner,Value=jana},{Key=ManagedBy,Value=create-ec2.sh},{Key=Teardown,Value=true}]" \
    --query 'Instances[0].InstanceId' --output text)
  echo "Launched EC2 instance: $INSTANCE_ID"
else
  echo "Reusing existing EC2 instance: $INSTANCE_ID"
fi
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$INSTANCE_ID"
aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].[InstanceId,Placement.AvailabilityZone,PublicIpAddress]' \
  --output text | awk -F '\t' '{print "INSTANCE_ID=" $1 "\nAVAILABILITY_ZONE=" $2 "\nPUBLIC_IP=" $3}'
echo "AMI: Ubuntu 24.04 LTS; type: t3.micro; root: encrypted 16 GB gp3; IMDSv2 required (hop limit 2)."
echo "No 5 GB data volume is created by this script; data-volume setup belongs to Nour."
