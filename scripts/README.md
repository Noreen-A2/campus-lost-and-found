# scripts/ — AWS and Azure CLI automation

All scripts follow the conventions in [CONTRIBUTING.md §4](../CONTRIBUTING.md#4-script-conventions-aws-and-azure): `#!/usr/bin/env bash`, `set -euo pipefail`, settings from untracked `infra.env`, clear progress logs, no hard-coded IDs or secrets. AWS scripts are executed by Noreen in the single Learner Lab account; Azure scripts by the Azure Operator.

| Folder | Author | Planned scripts |
|--------|--------|-----------------|
| `aws/network/` | Jana | VPC + public/private subnets + IGW + route tables, security group, EC2 launch (IMDSv2 hop 2, LabInstanceProfile, 16 GB encrypted root), optional S3 Gateway Endpoint, `boundary-tests.sh`, `update-sg-mcp-https.sh`, console runbook |
| `aws/storage/` | Nour | `test-denied-iam.sh`, EBS create/attach/format/mount (+ fstab), EBS snapshot/restore test, S3 bucket hardening, same-key versioning + presigned URL test |
| `aws/ops/` | Maryam | `ec2-restart-and-status.sh` (+ DuckDNS refresh), `ebs-snapshot.sh`, `db-backup-to-s3.sh`, `db-restore-from-s3.sh`, `aws-teardown.sh` |
| `azure/network/` | Jana | VM SKU check, resource group, VNet (public/private subnets), NSG, Ubuntu 24.04 VM |
| `azure/storage/` | Nour | Managed Disk attach/mount, disk snapshot + recovery, storage account + private container, SAS URL, RBAC assignment |
| `azure/ops/` | Maryam | 3+ explained `az` commands across 2+ services, `azure-teardown.sh` |
