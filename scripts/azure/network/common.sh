#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"; REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
[[ -f "$REPO_ROOT/infra.env" ]] && { set -a; source "$REPO_ROOT/infra.env"; set +a; }
: "${AZ_SUBSCRIPTION_ID:?Set AZ_SUBSCRIPTION_ID from infra.env}"
: "${AZ_LOCATION:?Set AZ_LOCATION from infra.env}"
: "${AZ_RESOURCE_GROUP:=rg-clf-bonus}"; : "${AZ_VNET_NAME:=vnet-clf}"; : "${AZ_NSG_NAME:=nsg-clf-web}"; : "${AZ_VM_NAME:=vm-clf-app}"
: "${AZ_ADMIN_CIDR:?Set AZ_ADMIN_CIDR to the Azure operator's public IPv4 /32}"
: "${AZ_VM_SIZE:=Standard_B1s}"; : "${AZ_ADMIN_USER:=azureuser}"
az account set --subscription "$AZ_SUBSCRIPTION_ID"
