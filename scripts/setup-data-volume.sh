
#!/usr/bin/env bash
set -euo pipefail

: "${DATA_DEVICE:?Please provide the data volume device, e.g. /dev/nvme1n1}"

MOUNT_POINT="/mnt/data"
DATA_DIRECTORY="/mnt/data/postgres"

if [[ $EUID -ne 0 ]]; then
  echo "Please run this script with sudo."
  exit 1
fi

if [[ ! -b "$DATA_DEVICE" ]]; then
  echo "Error: Invalid data volume device."
  exit 1
fi

ROOT_SOURCE=$(findmnt -n -o SOURCE /)
ROOT_DISK=$(lsblk -no PKNAME "$ROOT_SOURCE" | head -n 1)
DATA_DISK=$(lsblk -no PKNAME "$DATA_DEVICE" | head -n 1)

if [[ "$DATA_DEVICE" == "$ROOT_SOURCE" || \
      "$(basename "$DATA_DEVICE")" == "$ROOT_DISK" || \
      "$DATA_DISK" == "$ROOT_DISK" ]]; then
  echo "Error: Selected device may be the root disk. Aborting."
  exit 1
fi

if findmnt -rn -S "$DATA_DEVICE" >/dev/null; then
  echo "Error: Device is already mounted."
  exit 1
fi

FILESYSTEM=$(blkid -o value -s TYPE "$DATA_DEVICE" || true)

if [[ -z "$FILESYSTEM" ]]; then
  echo "Creating ext4 filesystem..."
  mkfs.ext4 "$DATA_DEVICE"
elif [[ "$FILESYSTEM" != "ext4" ]]; then
  echo "Error: Existing filesystem is not ext4. Aborting."
  exit 1
fi

UUID=$(blkid -o value -s UUID "$DATA_DEVICE")

mkdir -p "$MOUNT_POINT"

if ! grep -q "UUID=${UUID}" /etc/fstab; then
  echo "UUID=${UUID} ${MOUNT_POINT} ext4 defaults,nofail 0 2" >> /etc/fstab
fi

mount "$MOUNT_POINT"
mkdir -p "$DATA_DIRECTORY"

echo "Data volume setup completed successfully."
echo "Mounted at: ${MOUNT_POINT}"
echo "PostgreSQL directory: ${DATA_DIRECTORY}"
