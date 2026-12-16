# Cloud networking scripts — canonical layout

Jana owns the networking/compute scripts. The canonical updated locations are:

- AWS core: `scripts/aws/network/` (Issues #4–6)
- AWS MCP HTTPS security group: `scripts/aws/network/update-sg-mcp-https.sh` (Issue #33)
- Azure networking/compute: `scripts/azure/network/` (Issue #26)
- Shared local-only configuration template: repository-root `infra.env.example`

## Important ownership boundary

Do not edit, replace, or delete `scripts/setup-data-volume.sh`. Nour owns the encrypted 5 GB EBS data disk, filesystem, `/mnt/data` mount, snapshots and restore. Jana's EC2 script creates only the encrypted 16 GB gp3 root disk.

## Local checks only

Run `bash -n` against scripts locally. AWS provisioning is performed only by Noreen in her AWS Academy account. Azure provisioning is performed only by the approved Azure Operator after subscription, quota, region and cost checks. Do not run provisioning scripts just to test syntax.

## AWS execution order (Noreen only)

1. `create-vpc.sh`
2. `create-subnets.sh`
3. `create-igw.sh`
4. `configure-routes.sh`
5. `create-security-groups.sh`
6. `create-ec2.sh`
7. `boundary-tests.sh` and/or `test-network.sh` (read-only AWS API checks)

Scripts read repository-root `infra.env` when present. Copy `infra.env.example` to the untracked `infra.env`, then fill real values locally. Never commit `infra.env`, cloud credentials, DuckDNS tokens, or private keys.

The top-level scripts in `scripts/` are compatibility wrappers that forward to the canonical Plan v2 implementations in `scripts/aws/network/`. Use `scripts/aws/network/` for Jana's updated AWS network work; keep Nour's `scripts/setup-data-volume.sh` intact.

## Azure execution order (approved Azure Operator only)

1. `scripts/azure/network/01-check-vm-skus.sh`
2. `scripts/azure/network/02-create-network.sh`
3. `scripts/azure/network/03-create-vm.sh`
4. `scripts/azure/network/04-verify.sh`

Azure VM and public IP resources may incur charges. Confirm the student subscription, SKU quota and region first; delete the agreed Resource Group after evidence capture.
