#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
[[ "$AZURE_ADMIN_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo 'AZURE_ADMIN_CIDR must be IPv4 /32' >&2; exit 1; }
az group create --name "$AZURE_RG" --location "$AZURE_LOCATION" --output table
az network vnet create -g "$AZURE_RG" -n "$AZURE_VNET" --location "$AZURE_LOCATION" --address-prefixes 10.0.0.0/16 --subnet-name snet-clf-public --subnet-prefixes 10.0.1.0/24 --output table
az network vnet subnet create -g "$AZURE_RG" --vnet-name "$AZURE_VNET" -n snet-clf-private --address-prefixes 10.0.2.0/24 --output table
az network nsg create -g "$AZURE_RG" -n "$AZURE_NSG" --location "$AZURE_LOCATION" --output table
az network nsg rule create -g "$AZURE_RG" --nsg-name "$AZURE_NSG" -n Allow-HTTP --priority 100 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 80 443 --output table
az network nsg rule create -g "$AZURE_RG" --nsg-name "$AZURE_NSG" -n Allow-Admin-SSH --priority 110 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes "$AZURE_ADMIN_CIDR" --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 22 --output table
az network vnet subnet update -g "$AZURE_RG" --vnet-name "$AZURE_VNET" -n snet-clf-public --network-security-group "$AZURE_NSG" --output table
