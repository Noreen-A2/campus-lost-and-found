# AWS networking & compute — Jana (#5, #6)
Target follows CSE363 Full Project Plan v2 (16 Dec 2026): `us-east-1/us-east-1a`, VPC `10.0.0.0/16`, public `10.0.1.0/24`, private `10.0.2.0/24`; Ubuntu 24.04 `t3.micro`, encrypted 16 GiB gp3 root, IMDSv2 required (hop limit 2), `LabInstanceProfile`.
Web SG: TCP 80 public; TCP 22 from `ADMIN_CIDR` /32 only. No public 5432/8000. No NAT Gateway or Elastic IP; private subnet has no default route.
## Run order (AWS operator: Noreen only)
1. Copy root `infra.env.example` to untracked `infra.env`; set real `ADMIN_CIDR` to the current operator public IPv4 /32 and existing `KEY_NAME`. Never commit infra.env or credentials.
2. Run `create-vpc.sh`; save `VPC_ID`.
3. Run `create-subnets.sh`; save `PUBLIC_SUBNET_ID` and `PRIVATE_SUBNET_ID`.
4. Run `create-igw.sh`; save `IGW_ID`.
5. Run `configure-routes.sh`.
6. Run `create-security-groups.sh`; save `SG_ID`.
7. Run `create-ec2.sh`; save `INSTANCE_ID`.
8. Run `boundary-tests.sh` and capture redacted evidence.
Scripts use AWS CLI and validate existing resources before reuse. They do not prove external reachability. Noreen performs live execution in the approved AWS Academy Learner Lab.
## MCP HTTPS (#33)
`update-sg-mcp-https.sh` reconciles a dedicated MCP SG to TCP 443 public and TCP 22 from `ADMIN_CIDR`, attaches only that SG to `INSTANCE_ID` (thereby removing the web SG and port 80 from that instance), and validates the result. Run only during the agreed MCP deployment window with Noreen. Ali owns Caddy; Maryam owns DuckDNS refresh. This script does not register DNS or deploy Caddy.
## Ownership
Nour owns data-volume setup, filesystem, mount, snapshots and restore. This branch deliberately does not include or modify `scripts/setup-data-volume.sh`.
