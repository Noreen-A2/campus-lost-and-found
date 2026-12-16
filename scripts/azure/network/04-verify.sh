#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; source "$SCRIPT_DIR/common.sh"
az account show --query '{name:name,id:id,state:state}' -o table
az vm show -d -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --query '{name:name,powerState:powerState,publicIps:publicIps,privateIps:privateIps,location:location,size:hardwareProfile.vmSize}' -o table
az network vnet show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VNET_NAME" --query '{addressSpace:addressSpace.addressPrefixes,subnets:subnets[].{name:name,prefix:addressPrefix,nsg:networkSecurityGroup.id}}' -o json
az network nsg rule list -g "$AZ_RESOURCE_GROUP" --nsg-name "$AZ_NSG_NAME" --query "[].{name:name,access:access,source:sourceAddressPrefix,ports:destinationPortRange,priority:priority}" -o table
