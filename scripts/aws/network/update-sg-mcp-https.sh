#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${VPC_ID:?Set VPC_ID}"; : "${INSTANCE_ID:?Set INSTANCE_ID}"; : "${ADMIN_CIDR:?Set ADMIN_CIDR to admin IPv4 /32}"
[[ "$ADMIN_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo 'ADMIN_CIDR must be IPv4 /32' >&2; exit 1; }
AWS_REGION="${AWS_REGION:-us-east-1}"; ENV_NAME="${ENV_NAME:-lab}"; NAME="clf-$ENV_NAME-sg-mcp"
SG_ID=$(aws ec2 describe-security-groups --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$NAME" --query 'SecurityGroups[0].GroupId' --output text)
if [[ "$SG_ID" == None || -z "$SG_ID" ]]; then SG_ID=$(aws ec2 create-security-group --region "$AWS_REGION" --group-name "$NAME" --description 'MCP HTTPS only; admin SSH restricted' --vpc-id "$VPC_ID" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=$NAME},{Key=Project,Value=campus-lost-and-found},{Key=Course,Value=CSE363},{Key=Environment,Value=$ENV_NAME},{Key=Component,Value=mcp},{Key=Author,Value=jana111444},{Key=Operator,Value=noreen},{Key=ManagedBy,Value=script:update-sg-mcp-https.sh},{Key=Teardown,Value=true}]" --query GroupId --output text); fi
# Reconcile this dedicated MCP group to exactly HTTPS + restricted admin SSH.
OLD=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
if [[ "$OLD" != '[]' && "$OLD" != 'null' ]]; then aws ec2 revoke-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --ip-permissions "$OLD"; fi
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 443 --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --region "$AWS_REGION" --group-id "$SG_ID" --protocol tcp --port 22 --cidr "$ADMIN_CIDR"
# Attach HTTPS SG and detach old web SG so TCP/80 is no longer open on the MCP instance.
CURRENT=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].SecurityGroups[].GroupId' --output text)
aws ec2 modify-instance-attribute --region "$AWS_REGION" --instance-id "$INSTANCE_ID" --groups "$SG_ID"
# Confirm exact SG attachment and exact inbound ports.
ATTACHED=$(aws ec2 describe-instances --region "$AWS_REGION" --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].SecurityGroups[].GroupId' --output text)
[[ "$ATTACHED" == "$SG_ID" ]] || { echo "Expected only $SG_ID attached; got $ATTACHED" >&2; exit 1; }
RULES=$(aws ec2 describe-security-groups --region "$AWS_REGION" --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions' --output json)
python3 -c 'import json,sys; r=json.loads(sys.argv[1]); a=sys.argv[2]; ports={(x.get("FromPort"),x.get("ToPort")) for x in r if x.get("IpProtocol")=="tcp"}; assert ports=={(443,443),(22,22)},ports; ssh=[x for x in r if x.get("FromPort")==22]; assert len(ssh)==1 and [z.get("CidrIp") for z in ssh[0].get("IpRanges",[])]==[a]' "$RULES" "$ADMIN_CIDR"
echo "MCP_SG_ID=$SG_ID"; echo "Attached only MCP SG; TCP 443 public + TCP 22 $ADMIN_CIDR. Port 80 removed."
