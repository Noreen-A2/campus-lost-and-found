#!/usr/bin/env bash
# Shared settings for scripts/azure/storage/*.sh (Nour, issue #27).
# Sourced by the numbered scripts that run on the Azure Operator's machine.
# Variable names match infra.env.example and scripts/azure/network/ (Jana).
set -euo pipefail

STORAGE_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$STORAGE_SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

if [[ -f "$ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
else
    echo "ERROR: infra.env not found at $ENV_FILE (cp infra.env.example infra.env)." >&2
    exit 1
fi

command -v az >/dev/null 2>&1 || {
    echo "ERROR: Azure CLI (az) is not installed." >&2
    exit 1
}

: "${AZ_SUBSCRIPTION_ID:?Set AZ_SUBSCRIPTION_ID in infra.env}"
: "${AZ_LOCATION:?Set AZ_LOCATION in infra.env (the region chosen for the VM)}"
: "${AZ_RESOURCE_GROUP:=rg-clf-bonus}"
: "${AZ_VM_NAME:=vm-clf-app}"
: "${AZ_DATA_DISK_NAME:=disk-clf-data}"
: "${AZ_DATA_DISK_GB:=5}"
: "${AZ_DATA_DISK_SKU:=StandardSSD_LRS}"
: "${AZ_DATA_DISK_LUN:=0}"
: "${AZ_RESTORE_DISK_NAME:=${AZ_DATA_DISK_NAME}-restored}"
: "${AZ_RESTORE_DISK_LUN:=1}"
: "${AZ_STORAGE_CONTAINER:=lostfound-photos}"
: "${AZ_SAS_MINUTES:=2}"
: "${AZ_OWNER_TAG:=azure-operator}"
: "${AZ_RBAC_ROLE:=Storage Blob Data Contributor}"

# Required Azure tags (docs/conventions/naming.md section 2).
AZ_TAGS=(
    "project=campus-lost-and-found"
    "course=CSE363"
    "environment=bonus"
    "owner=$AZ_OWNER_TAG"
    "teardown=true"
)

log() {
    printf '[%s] %s\n' "$(date -u +%H:%M:%S)" "$*"
}

die() {
    echo "ERROR: $*" >&2
    exit 1
}

require_storage_account() {
    : "${AZ_STORAGE_ACCOUNT:?Set AZ_STORAGE_ACCOUNT in infra.env (stclf<suffix>, 3-24 lowercase letters/digits)}"
    [[ "$AZ_STORAGE_ACCOUNT" =~ ^stclf[a-z0-9]{1,19}$ ]] ||
        die "AZ_STORAGE_ACCOUNT '$AZ_STORAGE_ACCOUNT' must match stclf<suffix> (lowercase letters/digits, max 24 chars)."
}

# UTC timestamp N minutes from now, in the format az expects (GNU or BSD date).
utc_in_minutes() {
    local minutes="$1"
    date -u -d "+${minutes} minutes" '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null ||
        date -u -v "+${minutes}M" '+%Y-%m-%dT%H:%M:%SZ'
}

az account set --subscription "$AZ_SUBSCRIPTION_ID"
