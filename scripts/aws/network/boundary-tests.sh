#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
for v in VPC_ID PUBLIC_SUBNET_ID PRIVATE_SUBNET_ID IGW_ID SG_ID INSTANCE_ID ADMIN_CIDR; do [[ -n "${!v:-}" ]] || { echo "Set $v" >&2; exit 1; }; done
AWS_REGION="${AWS_REGION:-us-east-1}"; fail=0; pass(){ echo "PASS: $1"; }; bad(){ echo "FAIL: $1" >&2; fail=1; }
[[ $(aws ec2 describe-vpcs --region "$AWS_REGION" --vpc-ids "$VPC_ID" --query 'Vpcs[0].CidrBlock' --output text) == 10.0.0.0/16 ]] && pass VPC || bad VPC
[[ $(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PUBLIC_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text) == 10.0.1.0/24 ]] && pass public-subnet || bad public-subnet
[[ $(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PRIVATE_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text) == 10.0.2.0/24 ]] && pass private-subnet || bad private-subnet
PUB_RTB=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PUBLIC_SUBNET_ID" --query 'RouteTables[0].RouteTableId' --output text)
PRI_RTB=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PRIVATE_SUBNET_ID" --query 'RouteTables[0].RouteTableId' --output text)
PUB_ROUTE=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$PUB_RTB" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
PRI_ROUTE=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$PRI_RTB" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
[[ "$PUB_ROUTE" == "$IGW_ID" ]] && pass public-route || bad public-route
[[ "$PRI_ROUTE" == None || -z "$PRI_ROUTE" ]] && pass private-no-default-route || bad private-route
RULES=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
python3 -c 'import json,sys; r=json.loads(sys.argv[1]); a=sys.argv[2]; p={(x.get("FromPort"),x.get("ToPort")) for x in r if x.get("IpProtocol")=="tcp"}; ssh=[x for x in r if x.get("FromPort")==22]; assert (80,80) in p and (443,443) not in p and (22,22) in p; assert len(ssh)==1 and [z.get("CidrIp") for z in ssh[0].get("IpRanges",[])]==[a]' "$RULES" "$ADMIN_CIDR" && pass web-sg-policy || bad web-sg-policy
INFO=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0]' --output json)
python3 -c 'import json,sys; x=json.loads(sys.argv[1]); assert x["InstanceType"]=="t3.micro" and x["Placement"]["AvailabilityZone"]=="us-east-1a"; assert x["MetadataOptions"]["HttpTokens"]=="required" and x["MetadataOptions"]["HttpPutResponseHopLimit"]==2; assert x["IamInstanceProfile"]["Arn"].endswith("/LabInstanceProfile")' "$INFO" && pass ec2-config || bad ec2-config
VOL=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query "Reservations[0].Instances[0].BlockDeviceMappings[?DeviceName=='/dev/sda1' || DeviceName=='/dev/xvda'].Ebs.VolumeId | [0]" --output text)
[[ $(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$VOL" --query 'Volumes[0].[Size,VolumeType,Encrypted]' --output text) == $'16\tgp3\tTrue' ]] && pass root-volume || bad root-volume
echo "Read-only control-plane checks only; external reachability requires separate approved tests."
[[ "$fail" -eq 0 ]]
