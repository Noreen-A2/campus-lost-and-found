#!/usr/bin/env bash
set -euo pipefail
: "${VPC_ID:?Set VPC_ID}"
: "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"
: "${PRIVATE_SUBNET_ID:?Set PRIVATE_SUBNET_ID}"
: "${SG_ID:?Set SG_ID}"
: "${INSTANCE_ID:?Set INSTANCE_ID}"
AWS_REGION="${AWS_REGION:-us-east-1}"
FAIL=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; FAIL=1; }

VPC_CIDR=$(aws ec2 describe-vpcs --region "$AWS_REGION" --vpc-ids "$VPC_ID" --query 'Vpcs[0].CidrBlock' --output text)
[[ "$VPC_CIDR" == "10.20.0.0/16" ]] && pass "VPC CIDR is $VPC_CIDR" || fail "Unexpected VPC CIDR: $VPC_CIDR"

PUB_CIDR=$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PUBLIC_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text)
PRIV_CIDR=$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PRIVATE_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text)
[[ "$PUB_CIDR" == "10.20.1.0/24" ]] && pass "Public subnet CIDR is correct" || fail "Unexpected public subnet CIDR: $PUB_CIDR"
[[ "$PRIV_CIDR" == "10.20.2.0/24" ]] && pass "Private subnet CIDR is correct" || fail "Unexpected private subnet CIDR: $PRIV_CIDR"

RULES=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
python3 -c 'import json,sys; r=json.load(sys.stdin); ok80=any(x.get("IpProtocol")=="tcp" and x.get("FromPort")==80 and any(y.get("CidrIp")=="0.0.0.0/0" for y in x.get("IpRanges",[])) for x in r); ok22=any(x.get("IpProtocol")=="tcp" and x.get("FromPort")==22 and all(y.get("CidrIp")!="0.0.0.0/0" for y in x.get("IpRanges",[])) for x in r); bad=any(x.get("IpProtocol")=="tcp" and x.get("FromPort") in (5432,8000) and any(y.get("CidrIp")=="0.0.0.0/0" for y in x.get("IpRanges",[])) for x in r); sys.exit(0 if ok80 and ok22 and not bad else 1)' <<< "$RULES" \
  && pass "Security group allows HTTP, restricts SSH (not world-open), and does not expose 5432/8000 publicly" \
  || fail "Security group rules do not match expected policy"

PUB_RT=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PUBLIC_SUBNET_ID" --query 'RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`].GatewayId | [0]' --output text)
PRIV_RT=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PRIVATE_SUBNET_ID" --query 'RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`].GatewayId | [0]' --output text)
[[ "$PUB_RT" == igw-* ]] && pass "Public subnet has Internet Gateway default route" || fail "Public subnet route is missing or not an IGW route: $PUB_RT"
[[ "$PRIV_RT" == "None" || -z "$PRIV_RT" ]] && pass "Private subnet has no Internet default route (no NAT)" || fail "Private subnet unexpectedly has default route: $PRIV_RT"

aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].[InstanceType,Placement.AvailabilityZone,MetadataOptions.HttpTokens,MetadataOptions.HttpPutResponseHopLimit,BlockDeviceMappings[0].Ebs.VolumeSize,BlockDeviceMappings[0].Ebs.Encrypted]' --output table

echo "Network configuration checks are read-only. External curl/SSH reachability checks must be performed separately from an approved client."
if [[ "$FAIL" -ne 0 ]]; then exit 1; fi
echo "All scripted network configuration checks passed."
