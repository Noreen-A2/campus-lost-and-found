# Networking & Compute scripts (CSE363)

These scripts prepare the MVP network and EC2 configuration agreed with the team architect. They use AWS CLI and are **not** run as part of local development. The authorized team member operating the AWS account is responsible for execution.

## Final configuration

- Region: `us-east-1`; EC2/public subnet AZ: `us-east-1a` (private subnet defaults to the same AZ and can be overridden with `PRIVATE_AZ`).
- VPC: `10.20.0.0/16`.
- Public subnet: `10.20.1.0/24`; private subnet: `10.20.2.0/24`.
- Both subnets are created. The private subnet is intentionally unused in the MVP and has no default internet route.
- One Internet Gateway; only the public subnet route table receives `0.0.0.0/0 -> IGW`. No NAT Gateway.
- Security Group: public TCP/80; TCP/22 from the configurable administrator IPv4 `/32` only. No public TCP/5432 or TCP/8000; the dedicated project SG ingress is reconciled to only these approved rules.
- EC2: Ubuntu 24.04 LTS AMI from Canonical SSM parameter, `t3.micro`, encrypted 16 GB `gp3` root, auto-assigned public IPv4, `LabInstanceProfile`, IMDSv2 required and hop limit 2. No Elastic IP.
- No 5 GB data volume is created here. Data-volume creation/mounting and snapshots belong to Nour; that volume must use `DeleteOnTermination=false` in Nour's workflow.

## Prerequisites

1. AWS CLI v2 configured for the intended account and `us-east-1`.
2. Permissions for the VPC, subnet, route table, IGW, security group, EC2, SSM parameter read, and volume describe operations used below.
3. An existing EC2 key pair name (`KEY_NAME`).
4. Existing IAM instance profile named `LabInstanceProfile` with the required role.
5. Administrator's current public IPv4 address in `/32` form for `TEAM_CIDR`.
6. Bash and Python 3 on the machine executing the scripts.

## Execution order

Run each script in the same shell/session so exported IDs can be assigned from its printed `KEY=value` outputs. Set `ENV_NAME` to the agreed environment label (for example `shared`). Do not commit credentials or resource IDs.

```bash
export AWS_REGION=us-east-1
export ENV_NAME=shared
export PUBLIC_AZ=us-east-1a
export PRIVATE_AZ=us-east-1a
export AVAILABILITY_ZONE=us-east-1a

# 1. Create/reuse VPC; copy the printed VPC_ID into the variable.
./scripts/create-vpc.sh
export VPC_ID=<VPC_ID_from_output>

# 2. Create/reuse both subnets.
./scripts/create-subnets.sh
export PUBLIC_SUBNET_ID=<PUBLIC_SUBNET_ID_from_output>
export PRIVATE_SUBNET_ID=<PRIVATE_SUBNET_ID_from_output>

# 3. Create/attach IGW.
./scripts/create-igw.sh
export IGW_ID=<IGW_ID_from_output>

# 4. Create/associate route tables (public IGW route only).
./scripts/configure-routes.sh
export PUBLIC_ROUTE_TABLE_ID=<PUBLIC_ROUTE_TABLE_ID_from_output>
export PRIVATE_ROUTE_TABLE_ID=<PRIVATE_ROUTE_TABLE_ID_from_output>

# 5. Create/reconcile dedicated web SG.
export TEAM_CIDR=<ADMIN_PUBLIC_IPV4>/32
./scripts/create-security-groups.sh
export SG_ID=<SG_ID_from_output>

# 6. Launch or validate EC2.
export SUBNET_ID="$PUBLIC_SUBNET_ID"
export KEY_NAME=<existing_key_pair_name>
./scripts/create-ec2.sh
export INSTANCE_ID=<INSTANCE_ID_from_output>

# 7. Read-only AWS configuration checks (not external reachability tests).
./scripts/test-network.sh
```

Replace each placeholder with the exact value printed by the preceding script; angle-bracket placeholders are explanatory and are not literal shell syntax. Each script prints IDs as `KEY=value`. Scripts do not persist environment variables across separate shells.

## Expected outputs

- `create-vpc.sh`: `VPC_ID`.
- `create-subnets.sh`: `PUBLIC_SUBNET_ID`, `PRIVATE_SUBNET_ID`.
- `create-igw.sh`: `IGW_ID`.
- `configure-routes.sh`: `PUBLIC_ROUTE_TABLE_ID`, `PRIVATE_ROUTE_TABLE_ID`.
- `create-security-groups.sh`: `SG_ID`.
- `create-ec2.sh`: `INSTANCE_ID`, `AVAILABILITY_ZONE`, `PUBLIC_IP`, `ROOT_VOLUME_ID`.
- `test-network.sh`: PASS/FAIL checks for CIDRs, IGW attachment, route tables, ingress rules, EC2 metadata/profile/public IPv4, and root volume encryption/size/type.

## Verification notes

`test-network.sh` uses `AVAILABILITY_ZONE` (default `us-east-1a`) for its EC2 AZ check and performs read-only AWS API configuration checks. It does not prove that HTTP or SSH is reachable from an external client. Perform approved client-side `curl http://<PUBLIC_IP>/` and SSH checks separately, using the administrator IP and the team's approved access procedure. Do not expose PostgreSQL or application port 8000 publicly.

The scripts are designed to avoid duplicate creation and to stop on conflicting existing resources rather than silently replacing another team's configuration. Re-running `create-security-groups.sh` reconciles ingress on the dedicated `clf-${ENV_NAME}-sg-web` group by removing its existing inbound rules and restoring only the approved HTTP/SSH rules; do not use that SG for unrelated workloads.

No AWS deployment or live connectivity test is claimed by this repository change.
