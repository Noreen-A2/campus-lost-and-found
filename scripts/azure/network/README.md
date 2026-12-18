# Azure networking & compute — Jana (#26)

This is a bonus deployment and must only be run by the approved Azure operator after subscription, quota, region and cost are confirmed.

## Configuration
Resource group `$AZ_RESOURCE_GROUP` (default `rg-clf-bonus`); VNet `10.0.0.0/16`; public subnet `10.0.1.0/24`; private subnet `10.0.2.0/24`; NSG HTTP 80 and HTTPS 443 from Internet, SSH 22 only from `AZ_ADMIN_CIDR` /32; Ubuntu 24.04 VM, size `AZ_VM_SIZE` (default `Standard_B1s`).

All scripts source the repository-root, untracked `infra.env` using the agreed names: `AZ_SUBSCRIPTION_ID`, `AZ_LOCATION`, `AZ_RESOURCE_GROUP`, `AZ_VNET_NAME`, `AZ_NSG_NAME`, `AZ_VM_NAME`, `AZ_VM_SIZE`, `AZ_ADMIN_USER`, `AZ_ADMIN_CIDR`.

## Run order
1. Install Azure CLI, run `az login`, and set the approved `AZ_SUBSCRIPTION_ID` and selected `AZ_LOCATION` in local `infra.env`.
2. Confirm the Azure operator's current public IP /32 in `AZ_ADMIN_CIDR`; never use an example TEST-NET value.
3. Run `01-check-vm-skus.sh`; review available B-series sizes and the selected SKU. Separately confirm subscription quota and estimated cost.
4. Run `02-create-network.sh`, then `03-create-vm.sh`.
5. Run `04-verify.sh`; check the VM public IP, VNet/subnets and NSG rules.
6. The application owner must deploy the Docker Compose application to the VM. Verify browser access and `/health`; provisioning a VM alone does not meet the browser-reachability acceptance criterion.
7. Capture redacted CLI output and screenshots in `docs/evidence/azure/`.

## Written decisions
See [Azure deployment choices and AWS mapping](../../../docs/report/azure-deployment-justification.md) for VM size, OS, region selection criteria, AWS-to-Azure terminology mapping, and evidence gates.

Azure resources carry the required tags: `project`, `course`, `environment`, `owner`, `teardown`. This runbook does not claim live deployment. Never commit `infra.env`, credentials, tokens or private keys.
