#!/usr/bin/env bash
set -euo pipefail

# Purpose: delete only the dedicated Campus Lost and Found Azure bonus resource group.
# Required infra.env keys: AZ_SUBSCRIPTION_ID and AZ_RESOURCE_GROUP.
# Usage: bash scripts/azure/ops/azure-teardown.sh
# Expected output: inventory preview, explicit confirmation, then resource-group deletion.
# WARNING: destructive. Run only by the approved Azure operator after evidence is saved.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
ENV_FILE="$REPO_ROOT/infra.env"

[[ -f "$ENV_FILE" ]] || {
  echo "ERROR: infra.env not found. Copy infra.env.example to infra.env first." >&2
  exit 1
}

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

command -v az >/dev/null 2>&1 || {
  echo "ERROR: Azure CLI (az) is not installed." >&2
  exit 1
}

: "${AZ_SUBSCRIPTION_ID:?Set AZ_SUBSCRIPTION_ID in infra.env}"
: "${AZ_RESOURCE_GROUP:=rg-clf-bonus}"

if [[ "$AZ_RESOURCE_GROUP" != "rg-clf-bonus" ]]; then
  echo "ERROR: Refusing to delete unexpected resource group '$AZ_RESOURCE_GROUP'." >&2
  echo "This script is scoped only to rg-clf-bonus." >&2
  exit 1
fi

az account set --subscription "$AZ_SUBSCRIPTION_ID"

if [[ "$(az group exists --name "$AZ_RESOURCE_GROUP" --output tsv)" != "true" ]]; then
  echo "[ok] Resource group $AZ_RESOURCE_GROUP does not exist; nothing to delete."
  exit 0
fi

echo "[step] Current Azure subscription:"
az account show --query '{name:name,id:id}' --output table

echo
echo "[step] Resources that will be deleted from $AZ_RESOURCE_GROUP:"
az resource list --resource-group "$AZ_RESOURCE_GROUP" \
  --query '[].{name:name,type:type,location:location}' --output table

echo
echo "WARNING: This permanently deletes every resource in $AZ_RESOURCE_GROUP."
read -r -p "Type DELETE-rg-clf-bonus to continue: " CONFIRMATION

if [[ "$CONFIRMATION" != "DELETE-rg-clf-bonus" ]]; then
  echo "[ok] Confirmation did not match. No resources were deleted."
  exit 0
fi

echo "[step] Deleting resource group $AZ_RESOURCE_GROUP..."
az group delete --name "$AZ_RESOURCE_GROUP" --yes

echo "[step] Waiting for Azure to confirm resource-group removal..."
for attempt in {1..60}; do
  if [[ "$(az group exists --name "$AZ_RESOURCE_GROUP" --output tsv)" == "false" ]]; then
    echo "[ok] Resource group $AZ_RESOURCE_GROUP has been deleted."
    exit 0
  fi
  sleep 10
done

echo "ERROR: Azure has not confirmed deletion after 10 minutes. Check the resource group in the portal." >&2
exit 1
