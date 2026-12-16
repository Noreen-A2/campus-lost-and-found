#!/usr/bin/env bash
set -euo pipefail

# Create the hardened Storage Account and the private Blob container.
# Azure equivalent of scripts/aws/storage/create-s3-bucket.sh:
#   S3 Block Public Access   -> --allow-blob-public-access false, container --public-access off
#   S3 TLS-only policy       -> --https-only true, --min-tls-version TLS1_2
#   S3 SSE-S3                -> Storage Service Encryption (always on, Microsoft-managed keys)
#   S3 versioning            -> blob versioning
#   30-day noncurrent expiry -> lifecycle management policy on previous versions

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"
require_storage_account

log "Storage account: $AZ_STORAGE_ACCOUNT ($AZ_LOCATION)"
log "Container: $AZ_STORAGE_CONTAINER"

if az storage account show -g "$AZ_RESOURCE_GROUP" -n "$AZ_STORAGE_ACCOUNT" --query id -o tsv >/dev/null 2>&1; then
    log "Storage account already exists; re-applying the hardened settings."
    az storage account update \
        -g "$AZ_RESOURCE_GROUP" \
        -n "$AZ_STORAGE_ACCOUNT" \
        --https-only true \
        --min-tls-version TLS1_2 \
        --allow-blob-public-access false \
        --output none
else
    AVAILABLE="$(az storage account check-name -n "$AZ_STORAGE_ACCOUNT" --query nameAvailable -o tsv)"
    [[ "$AVAILABLE" == "true" ]] ||
        die "Storage account name $AZ_STORAGE_ACCOUNT is taken globally. Pick another stclf<suffix>."

    log "Creating storage account..."
    az storage account create \
        -g "$AZ_RESOURCE_GROUP" \
        -n "$AZ_STORAGE_ACCOUNT" \
        --location "$AZ_LOCATION" \
        --kind StorageV2 \
        --sku Standard_LRS \
        --access-tier Hot \
        --https-only true \
        --min-tls-version TLS1_2 \
        --allow-blob-public-access false \
        --tags "${AZ_TAGS[@]}" component=storage \
        --output none
fi

log "Enabling blob versioning..."
az storage account blob-service-properties update \
    -g "$AZ_RESOURCE_GROUP" \
    --account-name "$AZ_STORAGE_ACCOUNT" \
    --enable-versioning true \
    --output none

log "Expiring previous blob versions after 30 days..."
POLICY_FILE="$(mktemp)"
trap 'rm -f "$POLICY_FILE"' EXIT
cat > "$POLICY_FILE" <<'EOF'
{
  "rules": [
    {
      "enabled": true,
      "name": "expire-previous-versions-30d",
      "type": "Lifecycle",
      "definition": {
        "filters": { "blobTypes": ["blockBlob"] },
        "actions": { "version": { "delete": { "daysAfterCreationGreaterThan": 30 } } }
      }
    }
  ]
}
EOF
az storage account management-policy create \
    -g "$AZ_RESOURCE_GROUP" \
    --account-name "$AZ_STORAGE_ACCOUNT" \
    --policy "@$POLICY_FILE" \
    --output none

# Use the management plane (container-rm) so the operator does not need a
# data-plane role just to create the container.
if [[ "$(az storage container-rm exists -g "$AZ_RESOURCE_GROUP" --storage-account "$AZ_STORAGE_ACCOUNT" \
        -n "$AZ_STORAGE_CONTAINER" --query exists -o tsv)" == "true" ]]; then
    log "Container already exists."
else
    log "Creating private container..."
    az storage container-rm create \
        -g "$AZ_RESOURCE_GROUP" \
        --storage-account "$AZ_STORAGE_ACCOUNT" \
        -n "$AZ_STORAGE_CONTAINER" \
        --public-access off \
        --output none
fi

ACCESS="$(az storage container-rm show -g "$AZ_RESOURCE_GROUP" --storage-account "$AZ_STORAGE_ACCOUNT" \
    -n "$AZ_STORAGE_CONTAINER" --query publicAccess -o tsv)"
[[ "$ACCESS" == "None" ]] || die "Container public access is '$ACCESS', expected None."

echo
az storage account show -g "$AZ_RESOURCE_GROUP" -n "$AZ_STORAGE_ACCOUNT" \
    --query '{name:name,sku:sku.name,httpsOnly:enableHttpsTrafficOnly,minTls:minimumTlsVersion,publicBlobAccess:allowBlobPublicAccess,blobEncryption:encryption.services.blob.enabled,keySource:encryption.keySource}' \
    -o table

echo
log "SUCCESS: storage account hardened; container $AZ_STORAGE_CONTAINER is private."
echo "Next: bash scripts/azure/storage/05-test-blob-sas.sh"
