#!/usr/bin/env bash
set -Eeuo pipefail

# Safely prepare and mount the project's attached EBS data volume.
# Run on the EC2 Ubuntu instance as root:
# sudo bash mount-ebs-volume.sh vol-xxxxxxxxxxxxxxxxx

MOUNT_POINT="/mnt/data"

if [[ "$EUID" -ne 0 ]]; then
  echo "ERROR: Run this script with sudo or as root." >&2
  exit 1
fi

if [[ $# -ne 1 ]]; then
  echo "Usage: sudo bash $0 vol-xxxxxxxxxxxxxxxxx" >&2
  exit 1
fi

VOLUME_ID="$1"

if [[ ! "$VOLUME_ID" =~ ^vol-[0-9a-f]+$ ]]; then
  echo "ERROR: Invalid EBS volume ID: $VOLUME_ID" >&2
  exit 1
fi

EXPECTED_SERIAL="vol${VOLUME_ID#vol-}"

for command_name in lsblk blkid mkfs.ext4 wipefs udevadm findmnt mountpoint swapon; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "ERROR: Required command '$command_name' is not installed." >&2
    exit 1
  fi
done

if [[ ! -f /etc/fstab ]]; then
  echo "ERROR: /etc/fstab does not exist." >&2
  exit 1
fi

# Do not proceed if the target mount point is already occupied by another filesystem.
mkdir -p "$MOUNT_POINT"

if mountpoint -q "$MOUNT_POINT"; then
  echo "ERROR: $MOUNT_POINT is already mounted." >&2
  echo "Inspect it manually before running this script." >&2
  exit 1
fi

# Allow the operating system to discover the newly attached EBS device.
udevadm settle

DEVICE=""

while read -r name serial type; do
  serial="${serial//-/}"
  if [[ "$type" == "disk" && "$serial" == "$EXPECTED_SERIAL" ]]; then
    DEVICE="$name"
    break
  fi
done < <(lsblk --nodeps --noheadings --paths --output NAME,SERIAL,TYPE)

if [[ -z "$DEVICE" || ! -b "$DEVICE" ]]; then
  echo "ERROR: Could not find attached EBS volume $VOLUME_ID." >&2
  echo "Check that it is attached to this EC2 instance." >&2
  exit 1
fi

echo "Found EBS volume $VOLUME_ID at $DEVICE"

# Refuse to use a device that has partitions.
DEVICE_TREE="$(lsblk --noheadings --raw --paths --output NAME "$DEVICE")"
DEVICE_COUNT="$(printf '%s\n' "$DEVICE_TREE" | sed '/^[[:space:]]*$/d' | wc -l)"

if [[ "$DEVICE_COUNT" -ne 1 ]]; then
  echo "ERROR: The EBS device contains partitions or child devices." >&2
  echo "Refusing to format or mount it automatically." >&2
  lsblk "$DEVICE" >&2
  exit 1
fi

# Refuse to use a device that is mounted anywhere.
MOUNTED_PATHS="$(lsblk --noheadings --raw --paths --output MOUNTPOINTS "$DEVICE" | sed '/^[[:space:]]*$/d')"

if [[ -n "$MOUNTED_PATHS" ]]; then
  echo "ERROR: The EBS device is already mounted." >&2
  printf '%s\n' "$MOUNTED_PATHS" >&2
  exit 1
fi

# Refuse to use a device that is configured as swap.
DEVICE_REAL="$(readlink -f "$DEVICE")"

while read -r swap_device; do
  [[ -z "$swap_device" ]] && continue
  if [[ "$(readlink -f "$swap_device")" == "$DEVICE_REAL" ]]; then
    echo "ERROR: The EBS device is currently used as swap." >&2
    exit 1
  fi
done < <(swapon --noheadings --raw --output NAME)

# Inspect filesystem and disk signatures before making any changes.
FSTYPE="$(blkid -p -o value -s TYPE "$DEVICE" 2>/dev/null || true)"
PTTYPE="$(blkid -p -o value -s PTTYPE "$DEVICE" 2>/dev/null || true)"
SIGNATURES="$(wipefs --no-act --noheadings --output TYPE "$DEVICE" | sed '/^[[:space:]]*$/d' | sort -u)"

if [[ -n "$PTTYPE" ]]; then
  echo "ERROR: The EBS device contains a partition table ($PTTYPE)." >&2
  echo "Refusing to format it." >&2
  exit 1
fi

if [[ "$FSTYPE" == "ext4" ]]; then
  if [[ "$SIGNATURES" != "ext4" ]]; then
    echo "ERROR: Unexpected or multiple signatures found on the device." >&2
    echo "$SIGNATURES" >&2
    exit 1
  fi
  echo "Existing ext4 filesystem found; keeping its data."
elif [[ -z "$FSTYPE" && -z "$SIGNATURES" ]]; then
  echo "No filesystem or disk signatures found."
  echo "Creating a new ext4 filesystem..."
  mkfs.ext4 "$DEVICE"
  # Let udev publish /dev/disk/by-uuid/<uuid> before /etc/fstab is verified.
  udevadm settle
else
  echo "ERROR: The device contains an unexpected filesystem or signature." >&2
  echo "Filesystem type: ${FSTYPE:-none}" >&2
  echo "Signatures: ${SIGNATURES:-none}" >&2
  echo "Refusing to format it." >&2
  exit 1
fi

UUID="$(blkid -p -o value -s UUID "$DEVICE")"

if [[ -z "$UUID" ]]; then
  echo "ERROR: Could not read the filesystem UUID." >&2
  exit 1
fi

# Ensure /etc/fstab has exactly one correct entry with the required options.
FSTAB_MATCHES="$(awk -v mount="$MOUNT_POINT" '
  $1 !~ /^#/ && $2 == mount { print $0 }
' /etc/fstab)"

if [[ -n "$FSTAB_MATCHES" ]]; then
  MATCH_COUNT="$(printf '%s\n' "$FSTAB_MATCHES" | wc -l)"

  if [[ "$MATCH_COUNT" -ne 1 ]] || ! awk -v uuid="$UUID" -v mount="$MOUNT_POINT" '
    $1 !~ /^#/ && $1 == "UUID=" uuid && $2 == mount && $3 == "ext4" {
      found++
    }
    END { exit !(found == 1) }
  ' /etc/fstab; then
    echo "ERROR: $MOUNT_POINT has an unexpected or duplicate /etc/fstab entry." >&2
    exit 1
  fi

  CURRENT_OPTIONS="$(awk -v mount="$MOUNT_POINT" '
    $1 !~ /^#/ && $2 == mount { print $4 }
  ' /etc/fstab)"

  if [[ ",$CURRENT_OPTIONS," != *",nofail,"* ||
        ",$CURRENT_OPTIONS," != *",x-systemd.device-timeout=30,"* ]]; then
    echo "Updating the existing /etc/fstab entry with required safety options."

    FSTAB_BACKUP="/etc/fstab.backup.$(date +%Y%m%d%H%M%S)"
    cp -a /etc/fstab "$FSTAB_BACKUP"

    TEMP_FSTAB="$(mktemp)"
    if ! awk -v mount="$MOUNT_POINT" '
      $1 !~ /^#/ && $2 == mount {
        $4 = "defaults,nofail,x-systemd.device-timeout=30"
      }
      { print }
    ' /etc/fstab > "$TEMP_FSTAB"; then
      rm -f "$TEMP_FSTAB"
      echo "ERROR: Could not prepare updated /etc/fstab." >&2
      exit 1
    fi

    cat "$TEMP_FSTAB" > /etc/fstab
    rm -f "$TEMP_FSTAB"

    if ! findmnt --verify --tab-file /etc/fstab; then
      echo "ERROR: Updated /etc/fstab is invalid. Restoring backup." >&2
      cp -a "$FSTAB_BACKUP" /etc/fstab
      exit 1
    fi
  else
    echo "Correct /etc/fstab entry already exists."
  fi
else
  FSTAB_BACKUP="/etc/fstab.backup.$(date +%Y%m%d%H%M%S)"
  echo "Backing up /etc/fstab to $FSTAB_BACKUP"
  cp -a /etc/fstab "$FSTAB_BACKUP"

  printf 'UUID=%s %s ext4 defaults,nofail,x-systemd.device-timeout=30 0 2\n' \
    "$UUID" "$MOUNT_POINT" >> /etc/fstab

  if ! findmnt --verify --tab-file /etc/fstab; then
    echo "ERROR: Updated /etc/fstab is invalid. Restoring backup." >&2
    cp -a "$FSTAB_BACKUP" /etc/fstab
    exit 1
  fi
fi

# Mount using the UUID entry in /etc/fstab.
mount "$MOUNT_POINT"

CURRENT_UUID="$(findmnt --noheadings --raw --output UUID --target "$MOUNT_POINT")"

if [[ "$CURRENT_UUID" != "$UUID" ]]; then
  echo "ERROR: Mounted filesystem UUID does not match the EBS volume." >&2
  exit 1
fi

mkdir -p "$MOUNT_POINT/postgres"

echo
echo "SUCCESS: EBS volume is mounted."
echo "Volume ID: $VOLUME_ID"
echo "Device: $DEVICE"
echo "Filesystem: ext4"
echo "UUID: $UUID"
echo "Mount point: $MOUNT_POINT"
echo "PostgreSQL directory: $MOUNT_POINT/postgres"
echo
df -h "$MOUNT_POINT"
