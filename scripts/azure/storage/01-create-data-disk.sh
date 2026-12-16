#!/usr/bin/env bash
set -euo pipefail

# Create the encrypted Managed Disk for PostgreSQL data and attach it to the VM.
# Azure equivalent of scripts/aws/storage/create-ebs-volume.sh.
# Run on the Azure Operator's machine after scripts/azure/network/ created the VM.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"

log "Resource group: $AZ_RESOURCE_GROUP"
log "VM: $AZ_VM_NAME"
log "Disk: $AZ_DATA_DISK_NAME (${AZ_DATA_DISK_GB} GiB, $AZ_DATA_DISK_SKU, LUN $AZ_DATA_DISK_LUN)"

VM_LOCATION="$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" --query location -o tsv)" ||
    die "VM $AZ_VM_NAME not found in $AZ_RESOURCE_GROUP. Run scripts/azure/network/ first."

[[ "$VM_LOCATION" == "$AZ_LOCATION" ]] ||
    die "VM is in $VM_LOCATION but AZ_LOCATION is $AZ_LOCATION. A disk must be in the VM's region."

if az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_DISK_NAME" --query id -o tsv >/dev/null 2>&1; then
    log "Disk $AZ_DATA_DISK_NAME already exists; it will not be recreated."
else
    log "Creating managed disk..."
    az disk create \
        -g "$AZ_RESOURCE_GROUP" \
        -n "$AZ_DATA_DISK_NAME" \
        --location "$AZ_LOCATION" \
        --size-gb "$AZ_DATA_DISK_GB" \
        --sku "$AZ_DATA_DISK_SKU" \
        --tags "${AZ_TAGS[@]}" component=storage \
        --output none
fi

DISK_ID="$(az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_DISK_NAME" --query id -o tsv)"
ENCRYPTION_TYPE="$(az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_DISK_NAME" --query encryption.type -o tsv)"

# Managed disks are always encrypted at rest (server-side encryption).
# Fail if Azure reports anything other than an encryption-at-rest type.
[[ "$ENCRYPTION_TYPE" == EncryptionAtRest* ]] ||
    die "Unexpected disk encryption type: '${ENCRYPTION_TYPE:-none}'."
log "Encryption at rest: $ENCRYPTION_TYPE"

ATTACHED_LUN="$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" \
    --query "storageProfile.dataDisks[?managedDisk.id=='$DISK_ID'].lun | [0]" -o tsv)"

if [[ -n "$ATTACHED_LUN" ]]; then
    [[ "$ATTACHED_LUN" == "$AZ_DATA_DISK_LUN" ]] ||
        die "Disk is attached at LUN $ATTACHED_LUN, expected $AZ_DATA_DISK_LUN."
    log "Disk is already attached at LUN $ATTACHED_LUN."
else
    LUN_USED_BY="$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" \
        --query "storageProfile.dataDisks[?lun==\`$AZ_DATA_DISK_LUN\`].name | [0]" -o tsv)"
    [[ -z "$LUN_USED_BY" ]] || die "LUN $AZ_DATA_DISK_LUN is already used by disk '$LUN_USED_BY'."

    log "Attaching disk to $AZ_VM_NAME at LUN $AZ_DATA_DISK_LUN..."
    az vm disk attach \
        -g "$AZ_RESOURCE_GROUP" \
        --vm-name "$AZ_VM_NAME" \
        --name "$AZ_DATA_DISK_NAME" \
        --lun "$AZ_DATA_DISK_LUN" \
        --output none
fi

echo
az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_DISK_NAME" \
    --query '{name:name,sizeGb:diskSizeGB,sku:sku.name,state:diskState,encryption:encryption.type,location:location}' \
    -o table

echo
log "SUCCESS: $AZ_DATA_DISK_NAME is attached to $AZ_VM_NAME at LUN $AZ_DATA_DISK_LUN."
echo "Next, on the VM: sudo bash mount-data-disk.sh $AZ_DATA_DISK_LUN"
