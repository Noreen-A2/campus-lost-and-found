
#!/usr/bin/env bash
set -euo pipefail

: "${ENV_NAME:?Please set ENV_NAME}"
: "${SUBNET_ID:?Please provide the public subnet ID}"
: "${SG_ID:?Please provide the security group ID}"
: "${KEY_NAME:?Please provide the EC2 key pair name}"

AWS_REGION="${AWS_REGION:-us-east-1}"
INSTANCE_NAME="clf-${ENV_NAME}-ec2-app"
VOLUME_NAME="clf-${ENV_NAME}-ec2-volume"

echo "Looking up the latest Ubuntu 24.04 AMI..."

AMI_ID=$(aws ssm get-parameter \
  --region "$AWS_REGION" \
  --name "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id" \
  --query 'Parameter.Value' \
  --output text)

echo "Creating EC2 instance..."

INSTANCE_ID=$(aws ec2 run-instances \
  --region "$AWS_REGION" \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --key-name "$KEY_NAME" \
  --subnet-id "$SUBNET_ID" \
  --security-group-ids "$SG_ID" \
  --iam-instance-profile Name=LabInstanceProfile \
  --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=2" \
  --block-device-mappings '[
    {
      "DeviceName":"/dev/sda1",
      "Ebs":{
        "VolumeSize":16,
        "VolumeType":"gp3",
        "Encrypted":true,
        "DeleteOnTermination":true
      }
    },
    {
      "DeviceName":"/dev/sdf",
      "Ebs":{
        "VolumeSize":5,
        "VolumeType":"gp3",
        "Encrypted":true,
        "DeleteOnTermination":true
      }
    }
  ]' \
  --tag-specifications \
  "ResourceType=instance,Tags=[
    {Key=Name,Value=${INSTANCE_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=compute},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-ec2.sh},
    {Key=Teardown,Value=true}
  ]" \
  "ResourceType=volume,Tags=[
    {Key=Name,Value=${VOLUME_NAME}},
    {Key=Project,Value=campus-lost-and-found},
    {Key=Course,Value=CSE363},
    {Key=Environment,Value=${ENV_NAME}},
    {Key=Component,Value=compute},
    {Key=Owner,Value=jana},
    {Key=ManagedBy,Value=script:create-ec2.sh},
    {Key=Teardown,Value=true}
  ]" \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "EC2 instance created successfully: ${INSTANCE_ID}"
echo "AMI used: ${AMI_ID}"
echo "Instance type: t3.micro"
echo "Root volume: 16 GB gp3 encrypted"
echo "Data volume: 5 GB gp3 encrypted"
