
#!/usr/bin/env bash
set -Eeuo pipefail

# Safely mount a restored EBS volume read-only for verification.
# This script never formats, modifies, or overwrites the restored filesystem.
#
# Run on the EC2 Ubuntu instance as root:
# sudo bash mount-restored-ebs-volume.sh vol-xxxxxxxxxxxxxxxxx

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

[[ $EUID -eq 0 ]] || fail "Run this script with sudo."

[[ $# -eq 1 ]] || fail \
    "Usage: sudo bash $0 vol-xxxxxxxxxxxxxxxxx"

RESTORED_VOLUME_ID="$1"
MOUNT_POINT="/mnt/data-restore"

[[ "$RESTORED_VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]] || fail \
    "Invalid restored volume ID: $RESTORED_VOLUME_ID"

for cmd in lsblk blkid findmnt mount umount readlink tr tail swapon; do
    command -v "$cmd" >/dev/null 2>&1 || fail \
        "Required command not found: $cmd"
done

# Resolve the EBS volume ID to its Linux NVMe device.
# AWS NVMe serials contain the volume ID without the hyphen.
EXPECTED_SERIAL="${RESTORED_VOLUME_ID//-/}"

DEVICE=""

for path in /dev/nvme*n1; do
    [[ -b "$path" ]] || continue

    SERIAL="$(lsblk --nodeps --noheadings --raw --output SERIAL "$path" \
        | tr -d '[:space:]')"

    if [[ "$SERIAL" == "$EXPECTED_SERIAL" ]]; then
        DEVICE="$path"
        break
    fi
done

[[ -n "$DEVICE" ]] || fail \
    "Could not find a device matching $RESTORED_VOLUME_ID. Is it attached?"

DEVICE="$(readlink -f "$DEVICE")"

echo "Found restored volume device: $DEVICE"

# Refuse to mount a disk with partitions.
CHILD_DEVICES="$(lsblk --noheadings --raw --output NAME "$DEVICE" | tail -n +2)"

[[ -z "$CHILD_DEVICES" ]] || fail \
    "The restored device has child devices/partitions. Manual inspection is required."

# Confirm that the filesystem is ext4. Never create or repair a filesystem.
FILESYSTEM_TYPE="$(blkid -p -o value -s TYPE "$DEVICE" 2>/dev/null || true)"

[[ "$FILESYSTEM_TYPE" == "ext4" ]] || fail \
    "Expected ext4 filesystem, found '${FILESYSTEM_TYPE:-none}'. Refusing to mount."

# Refuse if the device or any child device is being used as swap.
DEVICE_TREE="$(lsblk --noheadings --raw --paths --output NAME "$DEVICE")"

while read -r SWAP_DEVICE; do
    [[ -n "$SWAP_DEVICE" ]] || continue

    SWAP_REAL="$(readlink -f "$SWAP_DEVICE")"

    while read -r DEVICE_PATH; do
        [[ -n "$DEVICE_PATH" ]] || continue

        if [[ "$(readlink -f "$DEVICE_PATH")" == "$SWAP_REAL" ]]; then
            fail "Restored volume or one of its child devices is currently used as swap."
        fi
    done <<< "$DEVICE_TREE"
done < <(swapon --noheadings --raw --show=NAME)

# Refuse if the device is already mounted anywhere.
if findmnt --source "$DEVICE" >/dev/null 2>&1; then
    findmnt --source "$DEVICE"
    fail "Restored volume is already mounted. Refusing to mount it again."
fi

# Refuse if the target mount point is already in use.
if findmnt --mountpoint "$MOUNT_POINT" >/dev/null 2>&1; then
    findmnt --mountpoint "$MOUNT_POINT"
    fail "$MOUNT_POINT is already mounted. Refusing to continue."
fi

mkdir -p "$MOUNT_POINT"

echo "Mounting restored volume read-only at $MOUNT_POINT..."

mount -t ext4 -o ro,noload "$DEVICE" "$MOUNT_POINT"

# Verify that the mount is read-only and points to the expected device.
MOUNT_SOURCE="$(findmnt --noheadings --output SOURCE --mountpoint "$MOUNT_POINT")"
MOUNT_OPTIONS="$(findmnt --noheadings --output OPTIONS --mountpoint "$MOUNT_POINT")"

if [[ "$(readlink -f "$MOUNT_SOURCE")" != "$DEVICE" ]]; then
    umount "$MOUNT_POINT" || true
    fail "Mounted source does not match the restored volume."
fi

if [[ ",$MOUNT_OPTIONS," != *",ro,"* ]]; then
    umount "$MOUNT_POINT" || true
    fail "Mount is not read-only."
fi

echo
echo "Restored volume mounted successfully in read-only mode."
echo "  Volume ID:   $RESTORED_VOLUME_ID"
echo "  Device:      $DEVICE"
echo "  Mount point: $MOUNT_POINT"
echo "  Filesystem:  $FILESYSTEM_TYPE"
echo "  Options:     $MOUNT_OPTIONS"
echo
echo "Contents for verification:"
ls -la "$MOUNT_POINT"

echo
echo "After verification, unmount it with:"
echo "sudo umount $MOUNT_POINT"
