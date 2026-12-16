#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
az vm list-skus --location "$AZURE_LOCATION" --resource-type virtualMachines --size Standard_B1s --all --output table
