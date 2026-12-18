#!/usr/bin/env bash
set -euo pipefail

# Create an incremental snapshot of the Azure data disk and wait until it is usable.
# Azure equivalent of scripts/aws/storage/create-ebs-snapshot.sh.
#
# For a recovery demo, first write a marker on the VM so the restore can be checked:
#   echo "recovery-marker $(date -u +%Y%m%dT%H%M%SZ)" | sudo tee /mnt/data/recovery-marker.txt && sync
# A snapshot of a running PostgreSQL is only crash-consistent; the logical
# pg_dump backup (Maryam's scripts) is the application-consistent copy.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"

DISK_ID="$(az disk show -g "$AZ_RESOURCE_GROUP" -n "$AZ_DATA_DISK_NAME" --query id -o tsv)" ||
    die "Disk $AZ_DATA_DISK_NAME not found. Run 01-create-data-disk.sh first."

SNAPSHOT_NAME="snap-clf-data-$(date -u +%Y%m%d%H%M)"
log "Creating incremental snapshot $SNAPSHOT_NAME of $AZ_DATA_DISK_NAME..."

az snapshot create \
    -g "$AZ_RESOURCE_GROUP" \
    -n "$SNAPSHOT_NAME" \
    --location "$AZ_LOCATION" \
    --source "$DISK_ID" \
    --incremental true \
    --sku Standard_LRS \
    --tags "${AZ_TAGS[@]}" component=backup \
    --output none

# Incremental snapshots copy data in the background; wait for 100% before
# creating a disk from it. Older API versions return no completionPercent.
for _ in $(seq 1 60); do
    PERCENT="$(az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$SNAPSHOT_NAME" --query completionPercent -o tsv)"
    STATE="$(az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$SNAPSHOT_NAME" --query provisioningState -o tsv)"
    if [[ "$STATE" == "Succeeded" && ( -z "$PERCENT" || "${PERCENT%%.*}" -ge 100 ) ]]; then
        break
    fi
    log "Snapshot state: $STATE, completion: ${PERCENT:-n/a}%. Waiting 10 s..."
    sleep 10
done

[[ "$STATE" == "Succeeded" ]] || die "Snapshot did not reach Succeeded (state: $STATE)."
[[ -z "$PERCENT" || "${PERCENT%%.*}" -ge 100 ]] || die "Snapshot copy not complete after 10 minutes (${PERCENT}%)."

ENCRYPTION_TYPE="$(az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$SNAPSHOT_NAME" --query encryption.type -o tsv)"
[[ "$ENCRYPTION_TYPE" == EncryptionAtRest* ]] || die "Unexpected snapshot encryption: '${ENCRYPTION_TYPE:-none}'."

echo
az snapshot show -g "$AZ_RESOURCE_GROUP" -n "$SNAPSHOT_NAME" \
    --query '{name:name,incremental:incremental,sizeGb:diskSizeGB,state:provisioningState,encryption:encryption.type,created:timeCreated}' \
    -o table

echo
log "SUCCESS: snapshot $SNAPSHOT_NAME is complete and encrypted at rest."
echo "Add to your local infra.env (do NOT commit):"
echo "AZ_DATA_SNAPSHOT_NAME=$SNAPSHOT_NAME"
