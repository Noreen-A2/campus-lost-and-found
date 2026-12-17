#!/usr/bin/env bash
set -euo pipefail

# Detach and delete the disk created by 03-restore-data-disk.sh.
# Same reason as scripts/aws/storage/cleanup-restored-ebs-volume.sh: the restored
# ext4 has the SAME UUID as disk-clf-data, so while both are attached a reboot
# can mount the copy at /mnt/data; it also costs money until deleted.
#
# First, ON THE VM:  sudo umount /mnt/data-restore
# Then:              bash scripts/azure/storage/07-cleanup-restored-disk.sh --unmounted

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"

CONFIRMED_UNMOUNTED="false"
[[ "${1:-}" == "--unmounted" ]] && CONFIRMED_UNMOUNTED="true"

[[ "$AZ_RESTORE_DISK_NAME" != "$AZ_DATA_DISK_NAME" ]] ||
    die "AZ_RESTORE_DISK_NAME equals AZ_DATA_DISK_NAME. Refusing to delete the original disk."

if ! az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_RESTORE_DISK_NAME" --query id -o tsv >/dev/null 2>&1; then
    log "Disk $AZ_RESTORE_DISK_NAME does not exist. Nothing to do."
    exit 0
fi

RESTORED_FROM="$(az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_RESTORE_DISK_NAME" --query 'tags."restored-from"' -o tsv)"
[[ "$RESTORED_FROM" == snap-clf-data-* ]] ||
    die "$AZ_RESTORE_DISK_NAME has no restored-from tag; it was not created by 03-restore-data-disk.sh."

DISK_ID="$(az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_RESTORE_DISK_NAME" --query id -o tsv)"
ATTACHED_LUN="$(az vm show -g "$AZ_RESOURCE_GROUP" -n "$AZ_VM_NAME" \
    --query "storageProfile.dataDisks[?managedDisk.id=='$DISK_ID'].lun | [0]" -o tsv)"

if [[ -n "$ATTACHED_LUN" ]]; then
    if [[ "$CONFIRMED_UNMOUNTED" != "true" ]]; then
        echo "$AZ_RESTORE_DISK_NAME is attached to $AZ_VM_NAME at LUN $ATTACHED_LUN."
        echo "1. On the VM run:  sudo umount /mnt/data-restore   (and check: findmnt /mnt/data-restore)"
        echo "2. Re-run this script with --unmounted"
        exit 2
    fi
    log "Detaching $AZ_RESTORE_DISK_NAME from $AZ_VM_NAME..."
    az vm disk detach -g "$AZ_RESOURCE_GROUP" --vm-name "$AZ_VM_NAME" --name "$AZ_RESTORE_DISK_NAME" --output none
fi

log "Deleting $AZ_RESTORE_DISK_NAME (restored from $RESTORED_FROM)..."
az disk delete -g "$AZ_RESOURCE_GROUP" -n "$AZ_RESTORE_DISK_NAME" --yes --output none

log "SUCCESS: restored disk detached and deleted. $AZ_DATA_DISK_NAME and the snapshot were not touched."
