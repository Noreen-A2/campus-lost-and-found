#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; source "$SCRIPT_DIR/common.sh"
echo "Checking ${AZ_VM_SIZE} in ${AZ_LOCATION}"
az vm list-skus --location "$AZ_LOCATION" --resource-type virtualMachines --all --query "[?name=='$AZ_VM_SIZE'].{name:name,locations:locations,restrictions:restrictions}" --output table
echo "Confirm subscription quota and cost separately; SKU listing does not guarantee quota."
