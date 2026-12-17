#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

KEY="${AZ_SSH_PUBLIC_KEY_PATH:-$HOME/.ssh/id_ed25519.pub}"
[[ -f "$KEY" ]] || { echo "SSH public key not found: $KEY" >&2; exit 1; }

az vm create -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --location "$AZ_LOCATION" \
  --image Ubuntu2404 --size "$AZ_VM_SIZE" --admin-username "$AZ_ADMIN_USER" \
  --ssh-key-values "$KEY" --vnet-name "$AZ_VNET_NAME" --subnet snet-clf-public \
  --nsg "$AZ_NSG_NAME" --public-ip-sku Standard --os-disk-size-gb 30 \
  --storage-sku Standard_LRS \
  --tags project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true \
  --output json

# az vm create also creates a NIC, public IP and managed OS disk. Apply the
# project tags to those child resources as well, not only to the VM itself.
TAGS=(project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true)
NIC_ID=$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --query 'networkProfile.networkInterfaces[0].id' --output tsv)
[[ -n "$NIC_ID" && "$NIC_ID" != None ]] || { echo "Could not resolve VM NIC resource ID" >&2; exit 1; }
az tag update --resource-id "$NIC_ID" --operation Merge --tags "${TAGS[@]}" --output none

PUBLIC_IP_ID=$(az network nic show --ids "$NIC_ID" --query 'ipConfigurations[0].publicIPAddress.id' --output tsv)
[[ -n "$PUBLIC_IP_ID" && "$PUBLIC_IP_ID" != None ]] || { echo "Could not resolve VM public IP resource ID" >&2; exit 1; }
az tag update --resource-id "$PUBLIC_IP_ID" --operation Merge --tags "${TAGS[@]}" --output none

OS_DISK_ID=$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --query 'storageProfile.osDisk.managedDisk.id' --output tsv)
[[ -n "$OS_DISK_ID" && "$OS_DISK_ID" != None ]] || { echo "Could not resolve VM managed OS disk resource ID" >&2; exit 1; }
az tag update --resource-id "$OS_DISK_ID" --operation Merge --tags "${TAGS[@]}" --output none

echo "PASS: project tags applied to VM, NIC, public IP and managed OS disk."
