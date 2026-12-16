#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
if [[ -f "$REPO_ROOT/infra.env" ]]; then set -a; source "$REPO_ROOT/infra.env"; set +a; fi
: "${AZURE_LOCATION:=eastus}"
: "${AZURE_RG:=rg-clf-bonus}"
: "${AZURE_VNET:=vnet-clf}"
: "${AZURE_NSG:=nsg-clf-web}"
: "${AZURE_VM:=vm-clf-app}"
: "${AZURE_ADMIN_CIDR:?Set AZURE_ADMIN_CIDR to your current public IPv4 /32}"
