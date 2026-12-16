#!/usr/bin/env bash
set -euo pipefail

# Run ON the Azure VM. Uses the VM's managed identity (no keys, no az CLI,
# no connection string) to prove the container-scoped RBAC assignment:
#   allowed: write, read and list blobs in the photos container
#   denied:  list containers / create a container at storage-account scope
# Azure counterpart of test-labrole-s3-access.sh + test-denied-iam.sh.
#
#   bash test-rbac-on-vm.sh <storage-account> [container]
# The access token is never printed.

[[ $# -ge 1 && $# -le 2 ]] || { echo "Usage: bash $0 <storage-account> [container]" >&2; exit 1; }
ACCOUNT="$1"
CONTAINER="${2:-lostfound-photos}"
[[ "$ACCOUNT" =~ ^[a-z0-9]{3,24}$ ]] || { echo "ERROR: invalid storage account name." >&2; exit 1; }
[[ "$CONTAINER" =~ ^[a-z0-9-]{3,63}$ ]] || { echo "ERROR: invalid container name." >&2; exit 1; }

for cmd in curl python3; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: $cmd is required." >&2; exit 1; }
done

API_VERSION="2023-11-03"
ENDPOINT="https://${ACCOUNT}.blob.core.windows.net"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
FAILURES=0
pass() { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; FAILURES=$((FAILURES + 1)); }

echo "== 1. Managed identity token from the instance metadata service =="
TOKEN_JSON="$(curl -sS --max-time 10 -H "Metadata: true" \
    "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F" || true)"
TOKEN="$(printf '%s' "$TOKEN_JSON" | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("access_token", ""))
except Exception:
    print("")')"
if [[ -z "$TOKEN" ]]; then
    echo "FAIL: no token. Is the system-assigned identity enabled (06-assign-rbac.sh)?"
    exit 1
fi
pass "Token issued to the VM identity (not shown)."

# Status code of a Blob REST call made with the identity token.
blob_call() {
    local method="$1" url="$2" body="${3:-}" out="${4:-/dev/null}"
    local args=(-sS --max-time 15 -o "$out" -w '%{http_code}' -X "$method"
        -H "Authorization: Bearer $TOKEN"
        -H "x-ms-version: $API_VERSION"
        -H "x-ms-date: $(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S GMT')")
    if [[ -n "$body" ]]; then
        args+=(-H "x-ms-blob-type: BlockBlob" --data-binary "@$body")
    elif [[ "$method" == "PUT" ]]; then
        args+=(-H "Content-Length: 0")
    fi
    curl "${args[@]}" "$url" || true
}

echo
echo "== 2. Allowed inside the container =="
BLOB_URL="$ENDPOINT/$CONTAINER/reports/test/rbac-check.txt"
printf 'RBAC check %s\n' "$(date -u +%Y%m%dT%H%M%SZ)" > "$TEMP_DIR/upload.txt"

CODE="$(blob_call PUT "$BLOB_URL" "$TEMP_DIR/upload.txt")"
if [[ "$CODE" == "201" ]]; then
    pass "Put Blob (HTTP 201)."
else
    fail "Put Blob returned HTTP $CODE (403 right after assignment: wait up to 10 minutes)."
fi

CODE="$(blob_call GET "$BLOB_URL" "" "$TEMP_DIR/download.txt")"
if [[ "$CODE" == "200" ]] && cmp -s "$TEMP_DIR/upload.txt" "$TEMP_DIR/download.txt"; then
    pass "Get Blob returned the same content (HTTP 200)."
else
    fail "Get Blob returned HTTP $CODE or different content."
fi

CODE="$(blob_call GET "$ENDPOINT/$CONTAINER?restype=container&comp=list&prefix=reports/test/")"
if [[ "$CODE" == "200" ]]; then
    pass "List Blobs in $CONTAINER (HTTP 200)."
else
    fail "List Blobs returned HTTP $CODE."
fi

echo
echo "== 3. Denied outside the container scope =="
CODE="$(blob_call GET "$ENDPOINT/?comp=list" "" "$TEMP_DIR/list-containers.xml")"
if [[ "$CODE" == "403" ]]; then
    pass "List Containers at account scope denied (HTTP 403 $(grep -o '<Code>[^<]*' "$TEMP_DIR/list-containers.xml" | sed 's/<Code>//' || true))."
else
    fail "List Containers returned HTTP $CODE; expected 403."
fi

DENIED_CONTAINER="clf-rbac-denied-$(date -u +%H%M%S)"
CODE="$(blob_call PUT "$ENDPOINT/$DENIED_CONTAINER?restype=container" "" "$TEMP_DIR/create-container.xml")"
if [[ "$CODE" == "403" ]]; then
    pass "Create Container '$DENIED_CONTAINER' denied (HTTP 403 $(grep -o '<Code>[^<]*' "$TEMP_DIR/create-container.xml" | sed 's/<Code>//' || true))."
else
    fail "Create Container returned HTTP $CODE; expected 403. The role scope is too broad."
fi

echo
if [[ "$FAILURES" -eq 0 ]]; then
    echo "RESULT: PASS. The VM identity can use only the $CONTAINER container."
    exit 0
fi
echo "RESULT: FAIL ($FAILURES check(s) failed)."
exit 1
