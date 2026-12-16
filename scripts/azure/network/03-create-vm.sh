#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
: "${AZURE_VM_SIZE:=Standard_B1s}"
: "${AZURE_ADMIN_USERNAME:=azureuser}"
: "${AZURE_SSH_PUBLIC_KEY_PATH:=$HOME/.ssh/id_ed25519.pub}"
[[ -f "$AZURE_SSH_PUBLIC_KEY_PATH" ]] || { echo "SSH public key not found: $AZURE_SSH_PUBLIC_KEY_PATH" >&2; exit 1; }
# No password is generated or stored; use an SSH public key.
args=(-g "$AZURE_RG" -n "$AZURE_VM" --location "$AZURE_LOCATION" --image Ubuntu2404 --size "$AZURE_VM_SIZE" --admin-username "$AZURE_ADMIN_USERNAME" --ssh-key-values "$AZURE_SSH_PUBLIC_KEY_PATH" --vnet-name "$AZURE_VNET" --subnet snet-clf-public --nsg "$AZURE_NSG" --public-ip-sku Standard --os-disk-size-gb 30 --storage-sku Standard_LRS --output json)
if [[ -n "${AZURE_DNS_LABEL:-}" ]]; then args+=(--public-ip-address-dns-name "$AZURE_DNS_LABEL"); fi
az vm create "${args[@]}"
