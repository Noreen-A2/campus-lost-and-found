
#!/usr/bin/env bash
set -Eeuo pipefail

# Safely prepare and mount the project's attached EBS data volume.
# Run on the EC2 Ubuntu instance as root:
# sudo bash mount-ebs-volume.sh vol-xxxxxxxxxxxxxxxxx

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

MOUNT_POINT="/mnt/data"
EXPECTED_SERIAL="vol${VOLUME_ID#vol-}"

command -v lsblk >/dev/null 2>&1 || {
  echo "ERROR: lsblk is not installed." >&2
  exit 1
}

command -v blkid >/dev/null 2>&1 || {
  echo "ERROR: blkid is not installed." >&2
  exit 1
}

command -v mkfs.ext4 >/dev/null 2>&1 || {
  echo "ERROR: ext4 tools are not installed. Install e2fsprogs first." >&2
  exit 1
}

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
  echo "Check that the volume is attached to this EC2 instance." >&2
  exit 1
fi

echo "Found EBS volume $VOLUME_ID at $DEVICE"

# Never format a device that already contains a filesystem.
FSTYPE=""
if FSTYPE="$(blkid -o value -s TYPE "$DEVICE" 2>/dev/null)"; then
  if [[ "$FSTYPE" != "ext4" ]]; then
    echo "ERROR: Device already has filesystem '$FSTYPE'; refusing to format." >&2
    exit 1
  fi
  echo "Existing ext4 filesystem found; keeping its data."
else
  echo "No filesystem found. Creating ext4 filesystem..."
  mkfs.ext4 "$DEVICE"
fi

UUID="$(blkid -o value -s UUID "$DEVICE")"

if [[ -z "$UUID" ]]; then
  echo "ERROR: Could not read filesystem UUID." >&2
  exit 1
fi

mkdir -p "$MOUNT_POINT"

# Refuse to overwrite an existing mount configuration for another device.
if awk -v mount="$MOUNT_POINT" '
  $1 !~ /^#/ && $2 == mount { found=1 }
  END { exit !found }
' /etc/fstab; then
  if ! awk -v uuid="$UUID" -v mount="$MOUNT_POINT" '
    $1 == "UUID=" uuid && $2 == mount && $3 == "ext4" { found=1 }
    END { exit !found }
  ' /etc/fstab; then
    echo "ERROR: $MOUNT_POINT already has a different /etc/fstab entry." >&2
    exit 1
  fi
else
  echo "Backing up /etc/fstab..."
  cp -a /etc/fstab "/etc/fstab.backup.$(date +%Y%m%d%H%M%S)"

  echo "Adding persistent mount entry..."
  printf 'UUID=%s %s ext4 defaults,nofail,x-systemd.device-timeout=30 0 2\n' \
    "$UUID" "$MOUNT_POINT" >> /etc/fstab
fi

if mountpoint -q "$MOUNT_POINT"; then
  CURRENT_UUID="$(findmnt -n -o UUID --target "$MOUNT_POINT")"
  if [[ "$CURRENT_UUID" != "$UUID" ]]; then
    echo "ERROR: $MOUNT_POINT is already mounted from a different filesystem." >&2
    exit 1
  fi
else
  mount "$MOUNT_POINT"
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
