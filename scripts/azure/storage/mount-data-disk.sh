#!/usr/bin/env bash
set -Eeuo pipefail

# Format (only if blank) and mount the Azure data disk at /mnt/data, persist it
# in /etc/fstab, and create /mnt/data/postgres.
# Azure equivalent of scripts/aws/storage/mount-ebs-volume.sh.
#
# Run ON the Azure VM as root (copy this file to the VM first):
#   sudo bash mount-data-disk.sh 0          # 0 = AZ_DATA_DISK_LUN
#
# On Azure the disk is found by its LUN, not by a serial number as on AWS NVMe.

MOUNT_POINT="${MOUNT_POINT:-/mnt/data}"
FSTAB_OPTIONS="defaults,nofail,x-systemd.device-timeout=30"

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

[[ "$EUID" -eq 0 ]] || fail "Run this script with sudo or as root."
[[ $# -eq 1 && "$1" =~ ^[0-9]+$ ]] || fail "Usage: sudo bash $0 <lun>   (for example: 0)"
LUN="$1"

for cmd in lsblk blkid mkfs.ext4 wipefs findmnt mountpoint readlink udevadm; do
    command -v "$cmd" >/dev/null 2>&1 || fail "Required command not found: $cmd"
done

# Resolve LUN -> block device. Ubuntu images on Azure ship udev rules that
# create one of these symlinks (newer azure-vm-utils, or older walinuxagent).
resolve_lun_device() {
    local lun="$1" link
    udevadm settle
    for link in "/dev/disk/azure/data/by-lun/$lun" "/dev/disk/azure/scsi1/lun$lun"; do
        if [[ -e "$link" ]]; then
            readlink -f "$link"
            return 0
        fi
    done
    return 1
}

DEVICE="$(resolve_lun_device "$LUN")" || {
    echo "Visible disks (HCTL ends with the LUN):" >&2
    lsblk -o NAME,HCTL,SIZE,TYPE,MOUNTPOINTS >&2 || true
    fail "No /dev/disk/azure symlink for LUN $LUN. Is the disk attached (01-create-data-disk.sh)?"
}
[[ -b "$DEVICE" ]] || fail "$DEVICE is not a block device."
echo "LUN $LUN resolves to $DEVICE"

# Never touch the OS disk.
ROOT_SOURCE="$(findmnt -n -o SOURCE /)"
ROOT_DISK="$(lsblk -no PKNAME "$ROOT_SOURCE" 2>/dev/null | head -n1 || true)"
if [[ -n "$ROOT_DISK" && "/dev/$ROOT_DISK" == "$DEVICE" ]]; then
    fail "$DEVICE is the OS disk. Refusing."
fi

# Refuse partitioned disks and disks that are already in use.
CHILDREN="$(lsblk --noheadings --raw --output NAME "$DEVICE" | tail -n +2)"
[[ -z "$CHILDREN" ]] || fail "$DEVICE has partitions. Inspect it manually."

if mountpoint -q "$MOUNT_POINT"; then
    CURRENT_SOURCE="$(readlink -f "$(findmnt -n -o SOURCE --mountpoint "$MOUNT_POINT")")"
    if [[ "$CURRENT_SOURCE" == "$DEVICE" ]]; then
        echo "$MOUNT_POINT is already mounted from $DEVICE. Nothing to do."
        mkdir -p "$MOUNT_POINT/postgres"
        findmnt "$MOUNT_POINT"
        exit 0
    fi
    fail "$MOUNT_POINT is already mounted from $CURRENT_SOURCE."
fi

[[ -z "$(lsblk --noheadings --raw --output MOUNTPOINTS "$DEVICE" | sed '/^$/d')" ]] ||
    fail "$DEVICE is mounted elsewhere."

FSTYPE="$(blkid -p -o value -s TYPE "$DEVICE" 2>/dev/null || true)"
PTTYPE="$(blkid -p -o value -s PTTYPE "$DEVICE" 2>/dev/null || true)"
SIGNATURES="$(wipefs --no-act --noheadings --output TYPE "$DEVICE" | sed '/^$/d' | sort -u)"

[[ -z "$PTTYPE" ]] || fail "$DEVICE has a partition table ($PTTYPE). Refusing to format."

if [[ "$FSTYPE" == "ext4" && "$SIGNATURES" == "ext4" ]]; then
    echo "Existing ext4 filesystem found; keeping its data."
elif [[ -z "$FSTYPE" && -z "$SIGNATURES" ]]; then
    echo "Blank disk. Creating ext4 filesystem..."
    mkfs.ext4 -q -L clf-data "$DEVICE"
    # Let udev publish /dev/disk/by-uuid/<uuid> before /etc/fstab is verified.
    udevadm settle
else
    fail "Unexpected filesystem or signatures on $DEVICE (type: ${FSTYPE:-none}; signatures: ${SIGNATURES:-none})."
fi

UUID="$(blkid -p -o value -s UUID "$DEVICE")"
[[ -n "$UUID" ]] || fail "Could not read the filesystem UUID."

# The mount point must exist before findmnt --verify checks the new entry.
mkdir -p "$MOUNT_POINT"

# Exactly one fstab entry for the mount point, by UUID, with nofail.
EXISTING="$(awk -v m="$MOUNT_POINT" '$1 !~ /^#/ && $2 == m' /etc/fstab)"
if [[ -n "$EXISTING" ]]; then
    [[ "$(printf '%s\n' "$EXISTING" | wc -l)" -eq 1 ]] || fail "Several /etc/fstab entries for $MOUNT_POINT."
    read -r F_SRC _ F_TYPE F_OPTS _ <<< "$EXISTING"
    [[ "$F_SRC" == "UUID=$UUID" && "$F_TYPE" == "ext4" ]] ||
        fail "/etc/fstab already has a different entry for $MOUNT_POINT: $EXISTING"
    [[ ",$F_OPTS," == *",nofail,"* ]] || fail "Existing /etc/fstab entry for $MOUNT_POINT lacks nofail."
    echo "Correct /etc/fstab entry already present."
else
    BACKUP="/etc/fstab.backup.$(date +%Y%m%d%H%M%S)"
    cp -a /etc/fstab "$BACKUP"
    echo "Backed up /etc/fstab to $BACKUP"
    printf 'UUID=%s %s ext4 %s 0 2\n' "$UUID" "$MOUNT_POINT" "$FSTAB_OPTIONS" >> /etc/fstab
    if ! findmnt --verify --tab-file /etc/fstab >/dev/null 2>&1; then
        cp -a "$BACKUP" /etc/fstab
        fail "New /etc/fstab did not verify; backup restored."
    fi
fi

# On many Azure sizes /mnt is the temporary (resource) disk. Mounting /mnt/data
# under it works (systemd orders the mounts), but the temp disk is wiped on
# deallocation, so only data on the managed disk itself is persistent.
if findmnt -n /mnt >/dev/null 2>&1; then
    echo "NOTE: /mnt is a separate mount ($(findmnt -n -o SOURCE /mnt)), usually the Azure temporary disk."
    echo "      $MOUNT_POINT is mounted on top of it from the managed disk, which is what persists."
fi

mount "$MOUNT_POINT"

MOUNTED_UUID="$(findmnt -n -o UUID --mountpoint "$MOUNT_POINT")"
[[ "$MOUNTED_UUID" == "$UUID" ]] || fail "Mounted UUID $MOUNTED_UUID does not match $UUID."

mkdir -p "$MOUNT_POINT/postgres"

echo
echo "SUCCESS: managed disk mounted."
echo "  LUN:          $LUN"
echo "  Device:       $DEVICE"
echo "  UUID:         $UUID"
echo "  Mount point:  $MOUNT_POINT"
echo "  PostgreSQL:   $MOUNT_POINT/postgres"
df -h "$MOUNT_POINT"
