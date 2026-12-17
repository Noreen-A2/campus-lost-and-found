#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; source "$SCRIPT_DIR/common.sh"
[[ "$AZ_ADMIN_CIDR" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}/32$ ]] || { echo 'AZ_ADMIN_CIDR must be IPv4 /32' >&2; exit 1; }
az group create --name "$AZ_RESOURCE_GROUP" --location "$AZ_LOCATION" --tags project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true --output table
az network vnet create -g "$AZ_RESOURCE_GROUP" -n "$AZ_VNET_NAME" --location "$AZ_LOCATION" --address-prefixes "${AZ_VNET_CIDR:-10.0.0.0/16}" --subnet-name snet-clf-public --subnet-prefixes "${AZ_PUBLIC_SUBNET_CIDR:-10.0.1.0/24}" --tags project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true --output table
az network vnet subnet create -g "$AZ_RESOURCE_GROUP" --vnet-name "$AZ_VNET_NAME" -n snet-clf-private --address-prefixes "${AZ_PRIVATE_SUBNET_CIDR:-10.0.2.0/24}" --output table
az network nsg create -g "$AZ_RESOURCE_GROUP" -n "$AZ_NSG_NAME" --location "$AZ_LOCATION" --tags project=campus-lost-and-found course=CSE363 environment=bonus owner=azure-operator teardown=true --output table
az network nsg rule create -g "$AZ_RESOURCE_GROUP" --nsg-name "$AZ_NSG_NAME" -n Allow-HTTP --priority 100 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 80 --output table
az network nsg rule create -g "$AZ_RESOURCE_GROUP" --nsg-name "$AZ_NSG_NAME" -n Allow-HTTPS --priority 105 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes Internet --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 443 --output table
az network nsg rule create -g "$AZ_RESOURCE_GROUP" --nsg-name "$AZ_NSG_NAME" -n Allow-Admin-SSH --priority 110 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes "$AZ_ADMIN_CIDR" --source-port-ranges '*' --destination-address-prefixes '*' --destination-port-ranges 22 --output table
az network vnet subnet update -g "$AZ_RESOURCE_GROUP" --vnet-name "$AZ_VNET_NAME" -n snet-clf-public --network-security-group "$AZ_NSG_NAME" --output table
