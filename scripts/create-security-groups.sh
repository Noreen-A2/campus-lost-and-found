#!/usr/bin/env bash
set -euo pipefail
# Compatibility wrapper: canonical Plan v2 implementation lives under scripts/aws/network/.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec "$SCRIPT_DIR/aws/network/create-security-groups.sh" "$@"
