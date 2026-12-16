#!/usr/bin/env bash
set -euo pipefail

# Prove the Blob container is private, versioned and HTTPS-only, and that a
# short-lived read-only SAS URL works and then expires.
# Azure equivalent of test-s3-versioning.sh + test-s3-security.sh + test-presigned-url.sh.
#
# Uses the account key only inside this process (AZURE_STORAGE_KEY env var,
# never printed). The SAS signature is redacted in the output.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/azure/storage/common.sh
source "$SCRIPT_DIR/common.sh"
require_storage_account
command -v curl >/dev/null 2>&1 || die "curl is required."
[[ "$AZ_SAS_MINUTES" =~ ^[0-9]+$ && "$AZ_SAS_MINUTES" -ge 1 && "$AZ_SAS_MINUTES" -le 60 ]] ||
    die "AZ_SAS_MINUTES must be 1-60 (short-lived)."

BLOB="reports/test/photo"
BASE_URL="https://${AZ_STORAGE_ACCOUNT}.blob.core.windows.net/${AZ_STORAGE_CONTAINER}/${BLOB}"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
FAILURES=0
pass() { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; FAILURES=$((FAILURES + 1)); }
redact_sas() { sed -E 's/sig=[^&]*/sig=<REDACTED>/'; }

AZURE_STORAGE_ACCOUNT="$AZ_STORAGE_ACCOUNT"
AZURE_STORAGE_KEY="$(az storage account keys list -g "$AZ_RESOURCE_GROUP" -n "$AZ_STORAGE_ACCOUNT" --query '[0].value' -o tsv)"
export AZURE_STORAGE_ACCOUNT AZURE_STORAGE_KEY
[[ -n "$AZURE_STORAGE_KEY" ]] || die "Could not read the storage account key."

echo "== 1. Same-key overwrite creates versions =="
for n in 1 2; do
    printf 'synthetic test photo, version %s, %s\n' "$n" "$(date -u +%Y%m%dT%H%M%SZ)" > "$TEMP_DIR/photo-$n"
    az storage blob upload --auth-mode key -c "$AZ_STORAGE_CONTAINER" -n "$BLOB" \
        -f "$TEMP_DIR/photo-$n" --overwrite true --output none
done
VERSIONS="$(az storage blob list --auth-mode key -c "$AZ_STORAGE_CONTAINER" --prefix "$BLOB" --include v \
    --query "length([?name=='$BLOB'])" -o tsv)"
if [[ "$VERSIONS" -ge 2 ]]; then
    pass "$VERSIONS versions of $BLOB are stored."
else
    fail "Expected at least 2 versions of $BLOB, found $VERSIONS."
fi

echo
echo "== 2. Anonymous access is refused =="
ANON="$(curl -sS --max-time 15 -o /dev/null -w '%{http_code}' "$BASE_URL" || true)"
if [[ "$ANON" =~ ^(403|404|409)$ ]]; then
    pass "Anonymous GET refused (HTTP $ANON)."
else
    fail "Anonymous GET returned HTTP $ANON."
fi

echo
echo "== 3. Short-lived read-only SAS works over HTTPS =="
EXPIRY="$(utc_in_minutes "$AZ_SAS_MINUTES")"
SAS="$(az storage blob generate-sas --auth-mode key -c "$AZ_STORAGE_CONTAINER" -n "$BLOB" \
    --permissions r --expiry "$EXPIRY" --https-only -o tsv)"
SAS_URL="${BASE_URL}?${SAS}"
echo "SAS URL (expires $EXPIRY): $(printf '%s' "$SAS_URL" | redact_sas)"

CODE="$(curl -sS --max-time 15 -o "$TEMP_DIR/download" -w '%{http_code}' "$SAS_URL" || true)"
if [[ "$CODE" == "200" ]] && cmp -s "$TEMP_DIR/download" "$TEMP_DIR/photo-2"; then
    pass "SAS download returned the latest version (HTTP 200)."
else
    fail "SAS download returned HTTP $CODE or wrong content."
fi

echo
echo "== 4. The same SAS over plain HTTP is refused (secure transfer required) =="
INSECURE="$(curl -sS --max-time 15 -o /dev/null -w '%{http_code}' "http://${SAS_URL#https://}" || true)"
if [[ "$INSECURE" =~ ^(400|403)$ ]]; then
    pass "HTTP request refused (HTTP $INSECURE)."
else
    fail "HTTP request returned $INSECURE."
fi

echo
echo "== 5. SAS expires =="
WAIT=$((AZ_SAS_MINUTES * 60 + 30))
echo "Waiting ${WAIT}s until the SAS has expired..."
sleep "$WAIT"
EXPIRED="$(curl -sS --max-time 15 -o "$TEMP_DIR/expired" -w '%{http_code}' "$SAS_URL" || true)"
if [[ "$EXPIRED" == "403" ]]; then
    pass "Expired SAS refused (HTTP 403 $(grep -o '<Code>[^<]*' "$TEMP_DIR/expired" | sed 's/<Code>//' || true))."
else
    fail "Expired SAS returned HTTP $EXPIRED."
fi

echo
if [[ "$FAILURES" -eq 0 ]]; then
    echo "RESULT: PASS. Blob container is private, versioned, HTTPS-only; SAS works then expires."
    exit 0
fi
echo "RESULT: FAIL ($FAILURES check(s) failed)."
exit 1
