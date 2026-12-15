# scripts/ — AWS CLI automation

**Owner:** Maryam (Automation & Cost) · **Milestone:** M3

## Planned scripts (minimum three operations across EC2, EBS, S3)
| Script | Purpose |
|--------|---------|
| `start-instance.sh` | Start the project EC2 instance (found by tags) and wait until running |
| `get-public-ip.sh` | Print the current public IP / URL after a lab restart |
| `check-status.sh` | Instance state, EBS attachment, S3 bucket reachability, `/healthz` result |
| `backup-db.sh` | Create EBS snapshot and upload `pg_dump` to `s3://<bucket>/backups/db/` |
| `teardown.sh` | Delete all tagged project resources, including S3 object versions (with confirmation prompt) |

## Rules
- Bash with `set -euo pipefail`; read `ENV_NAME` and region from environment or `.env`.
- Find resources by tags, never hard-coded IDs.
- Destructive scripts must ask for confirmation and support a dry run.
- Shared helpers go in `scripts/lib/`.
