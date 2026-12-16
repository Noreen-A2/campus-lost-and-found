#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

echo "== Active Azure subscription =="
az account show --query '{name:name,id:id,state:state,tenantId:tenantId}' --output table

echo "== VM details =="
az vm show -d -g "$AZURE_RG" -n "$AZURE_VM" \
  --query '{name:name,powerState:powerState,publicIps:publicIps,privateIps:privateIps,location:location,size:hardwareProfile.vmSize}' \
  --output table

echo "== VNet and subnet configuration =="
az network vnet show -g "$AZURE_RG" -n "$AZURE_VNET" \
  --query '{addressSpace:addressSpace.addressPrefixes,subnets:subnets[].{name:name,prefix:addressPrefix,nsg:networkSecurityGroup.id}}' \
  --output json

echo "== NSG inbound rules =="
az network nsg rule list -g "$AZURE_RG" --nsg-name "$AZURE_NSG" \
  --query "[].{name:name,direction:direction,access:access,protocol:protocol,source:sourceAddressPrefix,ports:destinationPortRange,priority:priority}" \
  --output table

echo "NOTE: This verifies Azure control-plane configuration only. Test browser HTTP/HTTPS after Ali/Hana deploy the application."
