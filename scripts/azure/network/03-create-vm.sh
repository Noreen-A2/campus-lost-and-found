#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; source "$SCRIPT_DIR/common.sh"
KEY="${AZ_SSH_PUBLIC_KEY_PATH:-$HOME/.ssh/id_ed25519.pub}"; [[ -f "$KEY" ]] || { echo "SSH public key not found: $KEY" >&2; exit 1; }
az vm create -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --location "$AZ_LOCATION" --image Ubuntu2404 --size "$AZ_VM_SIZE" --admin-username "$AZ_ADMIN_USER" --ssh-key-values "$KEY" --vnet-name "$AZ_VNET_NAME" --subnet snet-clf-public --nsg "$AZ_NSG_NAME" --public-ip-sku Standard --os-disk-size-gb 30 --storage-sku Standard_LRS --tags project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true --output json
