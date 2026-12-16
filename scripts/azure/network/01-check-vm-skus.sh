#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
echo "Checking Standard_B1s in Azure region: $AZURE_LOCATION"
az vm list-skus --location "$AZURE_LOCATION" --resource-type virtualMachines --all \
  --query "[?name=='Standard_B1s'].{name:name,locations:locations,restrictions:restrictions}" \
  --output json
