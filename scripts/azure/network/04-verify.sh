#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
az vm show -d -g "$AZURE_RG" -n "$AZURE_VM" --query '{name:name,powerState:powerState,publicIps:publicIps,privateIps:privateIps,location:location,size:hardwareProfile.vmSize}' --output table
az network vnet show -g "$AZURE_RG" -n "$AZURE_VNET" --query '{addressSpace:addressSpace.addressPrefixes,subnets:subnets[].{name:name,prefix:addressPrefix,nsg:networkSecurityGroup.id}}' --output json
az network nsg rule list -g "$AZURE_RG" --nsg-name "$AZURE_NSG" --output table
