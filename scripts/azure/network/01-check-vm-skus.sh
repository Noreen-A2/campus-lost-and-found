#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"
SKU="${AZURE_VM_SIZE:-Standard_B1s}"
echo "Checking $SKU in Azure region: $AZURE_LOCATION"
RESULT=$(az vm list-skus --location "$AZURE_LOCATION" --resource-type virtualMachines --all --query "[?name=='$SKU'].{name:name,locations:locations,restrictions:restrictions}" --output json)
printf '%s\n' "$RESULT"
python3 -c 'import json,sys; rows=json.loads(sys.argv[1]); region=sys.argv[2].lower(); sku=sys.argv[3]; matches=[r for r in rows if any(str(x).lower()==region for x in r.get("locations",[])) and not r.get("restrictions")]; sys.exit(0 if matches else 1)' "$RESULT" "$AZURE_LOCATION" "$SKU" || {
  echo "ERROR: $SKU is not listed as unrestricted in $AZURE_LOCATION. Choose an available SKU/region and rerun; this check does not prove subscription quota." >&2
  exit 1
}
echo "PASS: $SKU is listed without regional restrictions in $AZURE_LOCATION. Subscription quota and price still require separate confirmation."
