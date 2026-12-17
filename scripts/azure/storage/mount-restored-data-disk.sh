#!/usr/bin/env bash
set -Eeuo pipefail

# Mount the restored Azure data disk READ-ONLY at /mnt/data-restore and show
# the recovery marker. Never formats or repairs anything.
# Azure equivalent of scripts/aws/storage/mount-restored-ebs-volume.sh.
#
# Run ON the Azure VM as root:
#   sudo bash mount-restored-data-disk.sh 1      # 1 = AZ_RESTORE_DISK_LUN

MOUNT_POINT="${MOUNT_POINT:-/mnt/data-restore}"
LIVE_MOUNT_POINT="${LIVE_MOUNT_POINT:-/mnt/data}"

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

[[ "$EUID" -eq 0 ]] || fail "Run this script with sudo or as root."
[[ $# -eq 1 && "$1" =~ ^[0-9]+$ ]] || fail "Usage: sudo bash $0 <lun>   (for example: 1)"
LUN="$1"

for cmd in lsblk blkid findmnt mount umount readlink udevadm; do
    command -v "$cmd" >/dev/null 2>&1 || fail "Required command not found: $cmd"
done

udevadm settle
DEVICE=""
for link in "/dev/disk/azure/data/by-lun/$LUN" "/dev/disk/azure/scsi1/lun$LUN"; do
    if [[ -e "$link" ]]; then
        DEVICE="$(readlink -f "$link")"
        break
    fi
done
[[ -n "$DEVICE" && -b "$DEVICE" ]] || fail "No disk found at LUN $LUN. Did 03-restore-data-disk.sh attach it?"
echo "LUN $LUN resolves to $DEVICE"

DATA_SOURCE="$(findmnt -n -o SOURCE --mountpoint "$LIVE_MOUNT_POINT" 2>/dev/null || true)"
if [[ -n "$DATA_SOURCE" && "$(readlink -f "$DATA_SOURCE")" == "$DEVICE" ]]; then
    fail "$DEVICE is the live $LIVE_MOUNT_POINT disk, not the restored copy. Check the LUN."
fi

[[ -z "$(lsblk --noheadings --raw --output NAME "$DEVICE" | tail -n +2)" ]] ||
    fail "$DEVICE has partitions. Manual inspection required."

FSTYPE="$(blkid -p -o value -s TYPE "$DEVICE" 2>/dev/null || true)"
[[ "$FSTYPE" == "ext4" ]] || fail "Expected ext4 on the restored disk, found '${FSTYPE:-none}'. Refusing to mount."

if findmnt --source "$DEVICE" >/dev/null 2>&1; then
    fail "$DEVICE is already mounted."
fi
if findmnt --mountpoint "$MOUNT_POINT" >/dev/null 2>&1; then
    fail "$MOUNT_POINT is already in use."
fi

mkdir -p "$MOUNT_POINT"
# The restored filesystem has the same UUID as the original; mount it by
# device path (never by UUID) and read-only, without replaying the journal.
mount -t ext4 -o ro,noload "$DEVICE" "$MOUNT_POINT"

OPTIONS="$(findmnt -n -o OPTIONS --mountpoint "$MOUNT_POINT")"
if [[ ",$OPTIONS," != *",ro,"* ]]; then
    umount "$MOUNT_POINT" || true
    fail "Mount is not read-only."
fi

echo
echo "Restored disk mounted read-only at $MOUNT_POINT ($OPTIONS)."
ls -la "$MOUNT_POINT"

if [[ -f "$MOUNT_POINT/recovery-marker.txt" ]]; then
    echo
    echo "Recovery marker found on the restored disk:"
    cat "$MOUNT_POINT/recovery-marker.txt"
    if [[ -f "$LIVE_MOUNT_POINT/recovery-marker.txt" ]]; then
        if cmp -s "$LIVE_MOUNT_POINT/recovery-marker.txt" "$MOUNT_POINT/recovery-marker.txt"; then
            echo "PASS: marker matches the live disk."
        else
            echo "NOTE: marker differs from $LIVE_MOUNT_POINT/recovery-marker.txt (written after the snapshot?)."
        fi
    fi
else
    echo "NOTE: no recovery-marker.txt on the restored disk (see 02-snapshot-data-disk.sh header)."
fi

echo
echo "When evidence is captured: sudo umount $MOUNT_POINT"
