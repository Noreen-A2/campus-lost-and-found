# Azure networking & compute (Jana, issue #26)

## Proposed configuration

- One Resource Group: `rg-clf-bonus` (as required by Project Plan v2)
- Region default: `eastus` (must be confirmed against student subscription availability and price)
- VNet `10.0.0.0/16`; public subnet `10.0.1.0/24`; private subnet `10.0.2.0/24`
- NSG inbound: TCP 80/443 from Internet; TCP 22 only from current Azure operator IPv4 `/32`
- Ubuntu 24.04 LTS VM; default candidate `Standard_B1s`, subject to regional SKU restrictions and subscription quota

## Before provisioning

1. Install Azure CLI and run `az login`.
2. Confirm the intended Azure for Students subscription with `az account show` and `az account set --subscription <subscription-id>`.
3. Confirm the selected region, VM SKU restrictions, quota and estimated cost. `01-check-vm-skus.sh` prints the SKU locations and restrictions; a listed SKU is not proof that quota is available.
4. Create an untracked repository-root `infra.env` from `infra.env.example`; set `AZURE_ADMIN_CIDR` to the operator's current public IPv4 `/32` and check the SSH public key path.

## Execution order (single approved Azure Operator)

1. `01-check-vm-skus.sh`
2. `02-create-network.sh`
3. `03-create-vm.sh`
4. `04-verify.sh`

The scripts create the VNet/subnets/NSG and Ubuntu VM. The application container/browser demonstration is a shared deliverable with Ali and Hana; it is not complete until their Docker deployment is run and the app is opened successfully in a browser. Record the actual VM size, region, public IP, quota result and evidence in the report.

## Cleanup

After all screenshots/video and only after team approval, delete the bonus resource group:

```bash
az group delete --name "$AZURE_RG" --yes --no-wait
```

Azure VM, disks and public IP may incur charges. Do not provision until subscription, quota and cost are confirmed.
