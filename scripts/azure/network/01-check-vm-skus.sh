#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

echo "Burstable VM sizes available in $AZ_LOCATION (review restrictions before choosing):"
az vm list-skus --location "$AZ_LOCATION" --resource-type virtualMachines --all \
  --query "[?starts_with(name, 'Standard_B')].{name:name,locations:locations,restrictions:restrictions}" \
  --output table

echo
echo "Selected size: $AZ_VM_SIZE"
az vm list-skus --location "$AZ_LOCATION" --resource-type virtualMachines --all \
  --query "[?name=='$AZ_VM_SIZE'].{name:name,locations:locations,restrictions:restrictions}" \
  --output table
echo "Important: SKU availability does not guarantee subscription quota or free-credit coverage."
echo "The Azure Operator must confirm quota, estimated cost, and regional availability before provisioning."
