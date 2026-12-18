#!/usr/bin/env bash
set -euo pipefail

# Least-privilege RBAC: give the VM's system-assigned managed identity
# "Storage Blob Data Contributor" on the photos CONTAINER only (not the
# storage account, resource group or subscription), then prove the scope.
# Azure counterpart of LabInstanceProfile/LabRole + least-privilege-policy.json.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"
require_storage_account

log "Enabling the system-assigned managed identity on $AZ_VM_NAME..."
PRINCIPAL_ID="$(az vm identity assign -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --query systemAssignedIdentity -o tsv)"
[[ "$PRINCIPAL_ID" =~ ^[0-9a-f-]{36}$ ]] || die "Could not read the VM identity principal ID."
log "VM identity principal ID: $PRINCIPAL_ID"

ACCOUNT_ID="$(az storage account show -g "$AZ_RESOURCE_GROUP" -n "$AZ_STORAGE_ACCOUNT" --query id -o tsv)"
SCOPE="${ACCOUNT_ID}/blobServices/default/containers/${AZ_STORAGE_CONTAINER}"
log "Scope: .../storageAccounts/$AZ_STORAGE_ACCOUNT/blobServices/default/containers/$AZ_STORAGE_CONTAINER"

EXISTING="$(az role assignment list --assignee "$PRINCIPAL_ID" --scope "$SCOPE" --role "$AZ_RBAC_ROLE" \
    --query 'length(@)' -o tsv)"
if [[ "$EXISTING" -ge 1 ]]; then
    log "Role assignment already exists."
else
    log "Assigning '$AZ_RBAC_ROLE'..."
    # A new managed identity can take a minute to replicate; retry a few times.
    for attempt in 1 2 3 4 5; do
        if az role assignment create \
            --assignee-object-id "$PRINCIPAL_ID" \
            --assignee-principal-type ServicePrincipal \
            --role "$AZ_RBAC_ROLE" \
            --scope "$SCOPE" \
            --output none; then
            break
        fi
        [[ "$attempt" -lt 5 ]] || die "Role assignment failed. Record the exact error in docs/evidence/azure/."
        log "Retrying in 20 s (identity may still be replicating)..."
        sleep 20
    done
fi

echo
log "All role assignments of the VM identity, at any scope:"
az role assignment list --assignee "$PRINCIPAL_ID" --all \
    --query '[].{role:roleDefinitionName,scope:scope}' -o table

BROAD="$(az role assignment list --assignee "$PRINCIPAL_ID" --all \
    --query "[?!contains(scope, '/blobServices/default/containers/')] | length(@)" -o tsv)"
[[ "$BROAD" -eq 0 ]] || die "The VM identity has $BROAD assignment(s) broader than a container. Remove them."

echo
log "SUCCESS: the VM identity holds only '$AZ_RBAC_ROLE' on container $AZ_STORAGE_CONTAINER."
echo "Next, on the VM (RBAC can take up to ~10 minutes to apply):"
echo "  bash test-rbac-on-vm.sh $AZ_STORAGE_ACCOUNT $AZ_STORAGE_CONTAINER"
