#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

echo "Checking active Azure subscription..."
az account show --query '{name:name,id:id,state:state}' --output table

VM_JSON=$(az vm show --show-details --resource-group "$AZ_RESOURCE_GROUP" --name "$AZ_VM_NAME" --output json)
VNET_JSON=$(az network vnet show --resource-group "$AZ_RESOURCE_GROUP" --name "$AZ_VNET_NAME" --output json)
RULES_JSON=$(az network nsg rule list --resource-group "$AZ_RESOURCE_GROUP" --nsg-name "$AZ_NSG_NAME" --output json)

AZ_EXPECTED_VNET_CIDR="${AZ_VNET_CIDR:-10.0.0.0/16}"
AZ_EXPECTED_PUBLIC_CIDR="${AZ_PUBLIC_SUBNET_CIDR:-10.0.1.0/24}"
AZ_EXPECTED_PRIVATE_CIDR="${AZ_PRIVATE_SUBNET_CIDR:-10.0.2.0/24}"

VM_JSON="$VM_JSON" VNET_JSON="$VNET_JSON" RULES_JSON="$RULES_JSON" \
AZ_ADMIN_CIDR="$AZ_ADMIN_CIDR" AZ_VM_SIZE="$AZ_VM_SIZE" AZ_LOCATION="$AZ_LOCATION" \
AZ_EXPECTED_VNET_CIDR="$AZ_EXPECTED_VNET_CIDR" AZ_EXPECTED_PUBLIC_CIDR="$AZ_EXPECTED_PUBLIC_CIDR" \
AZ_EXPECTED_PRIVATE_CIDR="$AZ_EXPECTED_PRIVATE_CIDR" python3 - <<'PY'
import json
import os
import sys

vm = json.loads(os.environ["VM_JSON"])
vnet = json.loads(os.environ["VNET_JSON"])
rules = json.loads(os.environ["RULES_JSON"])

assert vm.get("powerState") == "VM running", f"VM is not running: {vm.get('powerState')}"
assert vm.get("publicIps"), "VM has no public IP"
assert vm.get("location", "").lower() == os.environ["AZ_LOCATION"].lower(), "VM is in an unexpected region"
assert vm.get("hardwareProfile", {}).get("vmSize") == os.environ["AZ_VM_SIZE"], "VM size differs from AZ_VM_SIZE"

prefixes = vnet.get("addressSpace", {}).get("addressPrefixes", [])
assert os.environ["AZ_EXPECTED_VNET_CIDR"] in prefixes, f"Unexpected VNet address space: {prefixes}"
subnets = {s["name"]: s for s in vnet.get("subnets", [])}
public = subnets.get("snet-clf-public")
private = subnets.get("snet-clf-private")
assert public and public.get("addressPrefix") == os.environ["AZ_EXPECTED_PUBLIC_CIDR"], "Public subnet missing or has wrong CIDR"
assert private and private.get("addressPrefix") == os.environ["AZ_EXPECTED_PRIVATE_CIDR"], "Private subnet missing or has wrong CIDR"
assert public.get("networkSecurityGroup", {}).get("id", "").lower().endswith("/" + os.environ["AZ_NSG_NAME"].lower()), "Public subnet is not associated with the expected NSG"

by_name = {r.get("name"): r for r in rules}
expected = {
    "Allow-HTTP": ("80", "Internet"),
    "Allow-HTTPS": ("443", "Internet"),
    "Allow-Admin-SSH": ("22", os.environ["AZ_ADMIN_CIDR"]),
}
for name, (port, source) in expected.items():
    rule = by_name.get(name)
    assert rule, f"Missing NSG rule: {name}"
    assert rule.get("direction") == "Inbound" and rule.get("access") == "Allow", f"{name} is not inbound Allow"
    assert str(rule.get("destinationPortRange", "")) == port, f"{name} has unexpected destination port"
    actual_source = rule.get("sourceAddressPrefix")
    if not actual_source and rule.get("sourceAddressPrefixes"):
        actual_source = rule["sourceAddressPrefixes"][0]
    assert actual_source == source, f"{name} source is {actual_source}, expected {source}"

print("PASS: VM running, public IP present, expected size and region")
print("PASS: VNet and both subnet CIDRs")
print("PASS: public subnet has an associated NSG")
print("PASS: HTTP/80, HTTPS/443 and administrator-only SSH/22 rules")
PY

echo "Configuration checks passed. Browser reachability and /health still require the application owner's deployment and an external browser check."
