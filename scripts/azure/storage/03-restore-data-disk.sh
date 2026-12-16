#!/usr/bin/env bash
set -euo pipefail

# Restore the data-disk snapshot to a NEW managed disk and attach it to the VM
# at a second LUN, leaving the original disk untouched.
# Azure equivalent of scripts/aws/storage/restore-ebs-snapshot.sh.
# Then, on the VM: sudo bash mount-restored-data-disk.sh <AZ_RESTORE_DISK_LUN>

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"

: "${AZ_DATA_SNAPSHOT_NAME:?Set AZ_DATA_SNAPSHOT_NAME in infra.env (printed by 02-snapshot-data-disk.sh)}"
[[ "$AZ_DATA_SNAPSHOT_NAME" =~ ^snap-clf-data-[0-9]{12}$ ]] ||
    die "AZ_DATA_SNAPSHOT_NAME '$AZ_DATA_SNAPSHOT_NAME' does not match snap-clf-data-<yyyymmddhhmm>."
[[ "$AZ_RESTORE_DISK_LUN" != "$AZ_DATA_DISK_LUN" ]] ||
    die "AZ_RESTORE_DISK_LUN must differ from AZ_DATA_DISK_LUN."

SNAPSHOT_ID="$(az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_SNAPSHOT_NAME" --query id -o tsv)" ||
    die "Snapshot $AZ_DATA_SNAPSHOT_NAME not found in $AZ_RESOURCE_GROUP."
SNAPSHOT_STATE="$(az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_SNAPSHOT_NAME" --query provisioningState -o tsv)"
[[ "$SNAPSHOT_STATE" == "Succeeded" ]] || die "Snapshot state is $SNAPSHOT_STATE, expected Succeeded."

if az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_RESTORE_DISK_NAME" --query id -o tsv >/dev/null 2>&1; then
    die "Disk $AZ_RESTORE_DISK_NAME already exists. Inspect or delete it before another restore."
fi

LUN_USED_BY="$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" \
    --query "storageProfile.dataDisks[?lun==\`$AZ_RESTORE_DISK_LUN\`].name | [0]" -o tsv)"
[[ -z "$LUN_USED_BY" ]] || die "LUN $AZ_RESTORE_DISK_LUN is already used by disk '$LUN_USED_BY'."

log "Creating $AZ_RESTORE_DISK_NAME from snapshot $AZ_DATA_SNAPSHOT_NAME..."
az disk create \
    -g "$AZ_RESOURCE_GROUP" \
    -n "$AZ_RESTORE_DISK_NAME" \
    --location "$AZ_LOCATION" \
    --source "$SNAPSHOT_ID" \
    --sku "$AZ_DATA_DISK_SKU" \
    --tags "${AZ_TAGS[@]}" component=storage restored-from="$AZ_DATA_SNAPSHOT_NAME" \
    --output none

log "Attaching $AZ_RESTORE_DISK_NAME at LUN $AZ_RESTORE_DISK_LUN..."
az vm disk attach \
    -g "$AZ_RESOURCE_GROUP" \
    --vm-name "$AZ_VM_NAME" \
    --name "$AZ_RESTORE_DISK_NAME" \
    --lun "$AZ_RESTORE_DISK_LUN" \
    --output none

echo
az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" \
    --query 'storageProfile.dataDisks[].{lun:lun,name:name,sizeGb:diskSizeGB}' -o table

echo
log "SUCCESS: restored disk attached. The original $AZ_DATA_DISK_NAME was not modified."
echo "Next, on the VM: sudo bash mount-restored-data-disk.sh $AZ_RESTORE_DISK_LUN"
echo "If Azure refuses any step, record the exact error in docs/evidence/azure/ instead of retrying."
