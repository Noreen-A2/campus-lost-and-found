# Azure networking & compute — Jana (#26)
This is a bonus deployment and must only be run by the approved Azure operator after subscription, quota, region and cost are confirmed.
## Configuration
Resource group `$AZ_RESOURCE_GROUP` (default `rg-clf-bonus`); VNet `10.0.0.0/16`; public subnet `10.0.1.0/24`; private subnet `10.0.2.0/24`; NSG HTTP 80 and HTTPS 443 from Internet, SSH 22 only from `AZ_ADMIN_CIDR` /32; Ubuntu 24.04 VM, size `AZ_VM_SIZE` (default Standard_B1s).
All scripts source the repository-root, untracked `infra.env` using the agreed names: `AZ_SUBSCRIPTION_ID`, `AZ_LOCATION`, `AZ_RESOURCE_GROUP`, `AZ_VNET_NAME`, `AZ_NSG_NAME`, `AZ_VM_NAME`, `AZ_VM_SIZE`, `AZ_ADMIN_USER`, `AZ_ADMIN_CIDR`.
## Run order
1. Install Azure CLI, `az login`, and set the approved `AZ_SUBSCRIPTION_ID` in local infra.env.
2. Confirm current Azure operator public IP /32 in `AZ_ADMIN_CIDR`; never use the example TEST-NET value.
3. Run `01-check-vm-skus.sh`; separately confirm subscription quota and cost.
4. Run `02-create-network.sh`, then `03-create-vm.sh`.
5. Run `04-verify.sh` and capture redacted evidence.
Azure resources carry the required tags: `project`, `course`, `environment`, `owner`, `teardown`. This runbook does not claim live deployment.
