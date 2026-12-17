#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"
: "${SG_ID:?Set SG_ID}"
: "${KEY_NAME:?Set KEY_NAME}"
ENV_NAME="${ENV_NAME:-lab}"
AWS_REGION="${AWS_REGION:-us-east-1}"
AZ="${AWS_AZ:-us-east-1a}"
NAME="clf-$ENV_NAME-ec2-app"
INSTANCE_ID=$(aws ec2 describe-instances --region "$AWS_REGION" --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text)
if [[ -z "$INSTANCE_ID" || "$INSTANCE_ID" == None ]]; then
  AMI=$(aws ssm get-parameter --region "$AWS_REGION" --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id --query Parameter.Value --output text)
  USER_DATA_FILE=$(mktemp)
  trap 'rm -f "$USER_DATA_FILE"' EXIT
  cat > "$USER_DATA_FILE" <<'USERDATA'
#!/usr/bin/env bash
set -euxo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
. /etc/os-release
CODENAME="${UBUNTU_CODENAME:-$VERSION_CODENAME}"
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
usermod -aG docker ubuntu
docker --version
docker compose version
USERDATA
  INSTANCE_ID=$(aws ec2 run-instances --region "$AWS_REGION" --image-id "$AMI" --instance-type "${INSTANCE_TYPE:-t3.micro}" --key-name "$KEY_NAME" --subnet-id "$PUBLIC_SUBNET_ID" --security-group-ids "$SG_ID" --iam-instance-profile Name="${INSTANCE_PROFILE:-LabInstanceProfile}" --placement "AvailabilityZone=$AZ" --metadata-options HttpTokens=required,HttpPutResponseHopLimit=2 --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":16,"VolumeType":"gp3","Encrypted":true,"DeleteOnTermination":true}}]' --associate-public-ip-address --user-data "file://$USER_DATA_FILE" --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-ec2.sh},{Key=Teardown,Value=true}]" "ResourceType=volume,Tags=[{Key=Name,Value=clf-$ENV_NAME-ebs-root},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=compute},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:create-ec2.sh},{Key=Teardown,Value=true}]" --query 'Instances[0].InstanceId' --output text)
  rm -f "$USER_DATA_FILE"; trap - EXIT
fi
aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$INSTANCE_ID"
INFO=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0]' --output json)
python3 -c 'import json,sys; x=json.loads(sys.argv[1]); assert x["SubnetId"]==sys.argv[2]; assert x["InstanceType"]==sys.argv[3]; assert x["Placement"]["AvailabilityZone"]==sys.argv[4]; assert sys.argv[5] in [g["GroupId"] for g in x["SecurityGroups"]]; assert x["MetadataOptions"]["HttpTokens"]=="required" and x["MetadataOptions"]["HttpPutResponseHopLimit"]==2; assert x["IamInstanceProfile"]["Arn"].endswith("/"+sys.argv[6])' "$INFO" "$PUBLIC_SUBNET_ID" "${INSTANCE_TYPE:-t3.micro}" "$AZ" "$SG_ID" "${INSTANCE_PROFILE:-LabInstanceProfile}"
AMI_ID=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].ImageId' --output text)
AMI_NAME=$(aws ec2 describe-images --region "$AWS_REGION" --image-ids "$AMI_ID" --query 'Images[0].Name' --output text)
[[ "$AMI_NAME" == *ubuntu-noble-24.04* ]] || { echo "Not Ubuntu 24.04: $AMI_NAME" >&2; exit 1; }
VOL=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query "Reservations[0].Instances[0].BlockDeviceMappings[?DeviceName=='/dev/sda1' || DeviceName=='/dev/xvda'].Ebs.VolumeId | [0]" --output text)
DETAIL=$(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$VOL" --query 'Volumes[0].[Size,VolumeType,Encrypted]' --output text)
[[ "$DETAIL" == $'16\tgp3\tTrue' ]] || { echo "Unexpected root volume: $DETAIL" >&2; exit 1; }
IP=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
echo "INSTANCE_ID=$INSTANCE_ID"; echo "PUBLIC_IP=$IP"; echo "ROOT_VOLUME_ID=$VOL"
echo "Docker Engine and Compose plugin are installed by cloud-init on newly launched instances."
echo "Allow cloud-init to finish, then verify: cloud-init status --wait && docker compose version"
