#!/usr/bin/env bash
set -euo pipefail

# Purpose: run read-only Azure CLI operations for the Campus Lost and Found bonus environment.
# Required infra.env keys: AZ_SUBSCRIPTION_ID, AZ_LOCATION, AZ_RESOURCE_GROUP,
# AZ_VM_NAME, AZ_STORAGE_ACCOUNT, AZ_STORAGE_CONTAINER.
# Usage: bash scripts/azure/ops/azure-ops.sh
# Expected output: VM state/IP, managed disks, and Blob container inventory.
# This script is read-only; it does not start, stop, create, or delete Azure resources.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

[[ -f "$ENV_FILE" ]] || {
  echo "ERROR: infra.env not found. Copy infra.env.example to infra.env first." >&2
  exit 1
}

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

command -v az >/dev/null 2>&1 || {
  echo "ERROR: Azure CLI (az) is not installed." >&2
  exit 1
}

: "${AZ_SUBSCRIPTION_ID:?Set AZ_SUBSCRIPTION_ID in infra.env}"
: "${AZ_LOCATION:?Set AZ_LOCATION in infra.env}"
: "${AZ_RESOURCE_GROUP:=rg-clf-bonus}"
: "${AZ_VM_NAME:=vm-clf-app}"
: "${AZ_STORAGE_ACCOUNT:?Set AZ_STORAGE_ACCOUNT in infra.env}"
: "${AZ_STORAGE_CONTAINER:=lostfound-photos}"

az account set --subscription "$AZ_SUBSCRIPTION_ID"

echo "[step] Confirming selected Azure subscription..."
az account show --query '{name:name,id:id,state:state}' --output table

echo
echo "[step] VM status and public/private IP addresses (Compute)..."
az vm show --show-details \
  --resource-group "$AZ_RESOURCE_GROUP" \
  --name "$AZ_VM_NAME" \
  --query '{name:name,powerState:powerState,location:location,size:hardwareProfile.vmSize,publicIps:publicIps,privateIps:privateIps}' \
  --output table

echo
echo "[step] Managed disks in the project resource group (Compute/Storage)..."
az disk list \
  --resource-group "$AZ_RESOURCE_GROUP" \
  --query '[].{name:name,sizeGiB:diskSizeGb,state:provisioningState,sku:sku.name}' \
  --output table

echo
echo "[step] Blob inventory in the private photos container (Storage)..."
az storage blob list \
  --account-name "$AZ_STORAGE_ACCOUNT" \
  --container-name "$AZ_STORAGE_CONTAINER" \
  --auth-mode login \
  --query '[].{name:name,size:properties.contentLength,lastModified:properties.lastModified}' \
  --output table

echo
echo "[ok] Read-only Azure inventory completed."
