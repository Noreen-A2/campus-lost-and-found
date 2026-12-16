#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
: "${VPC_ID:?Set VPC_ID}"
: "${PUBLIC_SUBNET_ID:?Set PUBLIC_SUBNET_ID}"
: "${PRIVATE_SUBNET_ID:?Set PRIVATE_SUBNET_ID}"
: "${IGW_ID:?Set IGW_ID}"
: "${SG_ID:?Set SG_ID}"
: "${INSTANCE_ID:?Set INSTANCE_ID}"
: "${TEAM_CIDR:?Set TEAM_CIDR to the approved admin IPv4 /32}"
AWS_REGION="${AWS_REGION:-us-east-1}"
FAIL=0
pass(){ echo "PASS: $1"; }
fail(){ echo "FAIL: $1" >&2; FAIL=1; }

VPC_CIDR=$(aws ec2 describe-vpcs --region "$AWS_REGION" --vpc-ids "$VPC_ID" --query 'Vpcs[0].CidrBlock' --output text)
[[ "$VPC_CIDR" == "10.0.0.0/16" ]] && pass "VPC CIDR" || fail "VPC CIDR is $VPC_CIDR"
PUB_CIDR=$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PUBLIC_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text)
PRIV_CIDR=$(aws ec2 describe-subnets --region "$AWS_REGION" --subnet-ids "$PRIVATE_SUBNET_ID" --query 'Subnets[0].CidrBlock' --output text)
[[ "$PUB_CIDR" == "10.0.1.0/24" ]] && pass "Public subnet CIDR" || fail "Public subnet CIDR is $PUB_CIDR"
[[ "$PRIV_CIDR" == "10.0.2.0/24" ]] && pass "Private subnet CIDR" || fail "Private subnet CIDR is $PRIV_CIDR"

IGW_VPC=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" --internet-gateway-ids "$IGW_ID" --query 'InternetGateways[0].Attachments[0].VpcId' --output text)
[[ "$IGW_VPC" == "$VPC_ID" ]] && pass "IGW attached to target VPC" || fail "IGW attachment is $IGW_VPC"
PUB_RTB=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PUBLIC_SUBNET_ID" --query 'RouteTables[0].RouteTableId' --output text)
PRIV_RTB=$(aws ec2 describe-route-tables --region "$AWS_REGION" --filters "Name=association.subnet-id,Values=$PRIVATE_SUBNET_ID" --query 'RouteTables[0].RouteTableId' --output text)
PUB_DEFAULT=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$PUB_RTB" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
PRIV_DEFAULT=$(aws ec2 describe-route-tables --region "$AWS_REGION" --route-table-ids "$PRIV_RTB" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0]" --output text)
[[ "$PUB_DEFAULT" == "$IGW_ID" ]] && pass "Public subnet default route targets IGW" || fail "Public default route target is $PUB_DEFAULT"
[[ "$PRIV_DEFAULT" == "None" || -z "$PRIV_DEFAULT" ]] && pass "Private subnet has no default internet route/NAT" || fail "Private default route unexpectedly targets $PRIV_DEFAULT"

RULES=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
if python3 -c 'import json,sys; rules=json.loads(sys.argv[1]); admin=sys.argv[2]; ranges=lambda r:[x.get("CidrIp") for x in r.get("IpRanges",[])]+[x.get("CidrIpv6") for x in r.get("Ipv6Ranges",[])]; http=any(r.get("IpProtocol")=="tcp" and r.get("FromPort")==80 and r.get("ToPort")==80 and "0.0.0.0/0" in ranges(r) for r in rules); ssh=[r for r in rules if r.get("IpProtocol")=="tcp" and r.get("FromPort")==22 and r.get("ToPort")==22]; ssh_ok=len(ssh)==1 and ranges(ssh[0])==[admin]; unsafe=[r for r in rules if r.get("IpProtocol")=="-1" or (r.get("IpProtocol")=="tcp" and (r.get("FromPort") is None or (r.get("FromPort")<=5432<=r.get("ToPort") or r.get("FromPort")<=8000<=r.get("ToPort"))))]; blocked=not any(r.get("IpProtocol")=="-1" and any(c in ("0.0.0.0/0","::/0") for c in ranges(r)) or r in unsafe and any(c in ("0.0.0.0/0","::/0") for c in ranges(r)) for r in rules); sys.exit(0 if http and ssh_ok and blocked else 1)' "$RULES" "$TEAM_CIDR"; then
  pass "SG HTTP public, SSH only from TEAM_CIDR, no public DB/app ingress"
else
  fail "Security group ingress policy mismatch"
fi

INSTANCE=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0]' --output json)
if python3 -c 'import json,sys; x=json.loads(sys.argv[1]); assert x.get("InstanceType")=="t3.micro"; assert x.get("Placement",{}).get("AvailabilityZone")=="us-east-1a"; assert x.get("MetadataOptions",{}).get("HttpTokens")=="required"; assert x.get("MetadataOptions",{}).get("HttpPutResponseHopLimit")==2; assert x.get("IamInstanceProfile",{}).get("Arn","").endswith("/LabInstanceProfile"); assert x.get("PublicIpAddress")' "$INSTANCE"; then
  pass "EC2 type, AZ, public IPv4, instance profile and IMDSv2 settings"
else
  fail "EC2 configuration mismatch"
fi
ROOT_VOLUME_ID=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query "Reservations[0].Instances[0].BlockDeviceMappings[?DeviceName=='/dev/sda1' || DeviceName=='/dev/xvda'].Ebs.VolumeId | [0]" --output text)
ROOT_DETAILS=$(aws ec2 describe-volumes --region "$AWS_REGION" --volume-ids "$ROOT_VOLUME_ID" --query 'Volumes[0].[Size,VolumeType,Encrypted]' --output text)
[[ "$ROOT_DETAILS" == $'16\tgp3\tTrue' ]] && pass "Encrypted 16 GB gp3 root volume" || fail "Root volume details: $ROOT_DETAILS"

echo "Checks above are read-only AWS configuration checks; they do not prove external HTTP/SSH reachability. Run approved client-side curl/SSH checks separately."
[[ "$FAIL" -eq 0 ]] || exit 1
echo "All read-only network configuration checks passed."
