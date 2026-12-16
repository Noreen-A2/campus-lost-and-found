# AWS networking & compute (Jana)

VPC `10.0.0.0/16`; public `10.0.1.0/24`; private `10.0.2.0/24`; `us-east-1a`; Ubuntu 24.04 `t3.micro`; encrypted 16 GiB gp3 root; IMDSv2 required, hop limit 2; HTTP 80 public and SSH 22 admin `/32`; no public 5432/8000; no NAT Gateway or Elastic IP. Private subnet has no IGW route. Nour owns the 5 GiB data disk, mount and snapshots; her `setup-data-volume.sh` is not modified.

Scripts: `create-vpc.sh`, `create-subnets.sh`, `create-igw.sh`, `configure-routes.sh`, `create-security-groups.sh`, `create-ec2.sh`, `boundary-tests.sh`. Set required IDs in the same shell after each output, or source untracked `infra.env` from repository root. AWS execution is by Noreen only. Run syntax checks locally; do not run provisioning commands in a personal AWS account.

`update-sg-mcp-https.sh` is a separate bonus-only SG (443 public + admin `/32` SSH); it is not the core web SG and should only be attached in the approved MCP sync.
