# AWS networking & compute (Jana)

## Target configuration from Project Plan v2

- Region/AZ: `us-east-1` / `us-east-1a`
- VPC: `10.0.0.0/16`; public subnet: `10.0.1.0/24`; private subnet: `10.0.2.0/24`
- Ubuntu Server 24.04 LTS EC2 `t3.micro`; encrypted 16 GiB gp3 root; IMDSv2 required, hop limit 2; `LabInstanceProfile`
- Web SG: TCP 80 from `0.0.0.0/0`; TCP 22 only from approved administrator `/32`; no public 5432 or 8000
- No NAT Gateway or Elastic IP. Private subnet has no default internet route.

**Authoritative target:** This deliverable follows Full Project Plan v2 (16 Dec 2026): VPC `10.0.0.0/16`, public subnet `10.0.1.0/24`, private subnet `10.0.2.0/24` in `us-east-1a`. The private subnet is created but has no default internet route and is not used for the public EC2 app in this MVP. The shared configuration and network/compute documentation are updated in this patch to match the new plan. Noreen remains the AWS operator and should review the PR before live execution.

## Run order (Noreen only; single AWS account owner)

1. Confirm `docs/integration/shared-configuration.md` matches the approved CIDRs and subnet policy.
2. Copy repository-root `infra.env.example` to untracked `infra.env`; set `ENV_NAME`, `TEAM_CIDR`, and `KEY_NAME` locally. Never commit `infra.env`.
3. Run `create-vpc.sh`, then set `VPC_ID` in the local `infra.env` from its output.
4. Run `create-subnets.sh`, then set `PUBLIC_SUBNET_ID` and `PRIVATE_SUBNET_ID` from its output. Both subnets are created; only the public subnet receives an IGW route.
5. Run `create-igw.sh`, then set `IGW_ID`.
6. Run `configure-routes.sh`.
7. Run `create-security-groups.sh`, then set `SG_ID`.
8. Set `KEY_NAME`; run `create-ec2.sh`. It accepts `PUBLIC_SUBNET_ID` directly (or legacy `SUBNET_ID`).
9. Set `INSTANCE_ID`; run `boundary-tests.sh` and capture redacted output in `docs/evidence/aws/`.

The scripts are parameterized and perform API validation, but a successful `bash -n` is only a syntax check. Live resource creation and reachability must be verified by Noreen in the approved AWS Academy Learner Lab account.

## Ownership boundary

Nour owns the encrypted 5 GiB data disk, filesystem, `/mnt/data` mount, snapshots and restore. Do not edit, replace or delete `scripts/setup-data-volume.sh`.

## MCP bonus (#33)

`update-sg-mcp-https.sh` creates a dedicated SG allowing TCP 443 publicly and SSH 22 from the administrator `/32`. It must be applied/attached only during the approved MCP deployment sync. It does not register DuckDNS or deploy Caddy. See `DUCKDNS-MCP.md`.
