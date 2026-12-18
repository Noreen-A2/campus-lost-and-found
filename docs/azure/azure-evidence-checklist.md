# Azure Evidence Checklist (Issue #31)

**Branch:** `feat/azure-bonus` · **Directory:** `docs/evidence/azure/` · **Status:** PENDING EVIDENCE. Evidence is captured by the Azure Operator (recommended Jana) in resource group `rg-clf-bonus`; Jowairya organizes it. Nothing has been captured.

File names follow `<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>` (CONTRIBUTING.md §6).

Redact: subscription ID, public IPs, storage keys, connection strings, SAS signatures (`sig=`), tokens, passwords, personal email.

| # | Item | Grading area | What to show | Owner | File name (proposed) | Status |
|---|---|---|---|---|---|---|
| 1 | Linux VM | VM & Docker | `vm-clf-app` overview, size, OS, region | Jana | `26-vm-overview-<yyyymmdd>.png` | PENDING EVIDENCE |
| 2 | Docker deployment | VM & Docker | `docker ps` on VM | Ali/Operator | `29-docker-ps-<yyyymmdd>.png` | PENDING EVIDENCE |
| 3 | Browser access | VM & Docker | App in browser (IP masked) | Operator | `28-browser-access-<yyyymmdd>.png` | PENDING EVIDENCE |
| 4 | VNet | Networking | `vnet-clf` 10.0.0.0/16 | Jana | `26-vnet-<yyyymmdd>.png` | PENDING EVIDENCE |
| 5 | Subnets | Networking | `snet-clf-public`, `snet-clf-private` | Jana | `26-subnets-<yyyymmdd>.png` | PENDING EVIDENCE |
| 6 | NSG rules | Networking | `nsg-clf-web`: HTTP/HTTPS, admin /32 SSH | Jana | `26-nsg-rules-<yyyymmdd>.png` | PENDING EVIDENCE |
| 7 | Managed Disk attached | Storage | `disk-clf-data` attached, `/mnt/data` mounted | Nour | `27-managed-disk-<yyyymmdd>.png` | PENDING EVIDENCE |
| 8 | Persistent data | Storage | DB data in `/mnt/data`; report survives container restart | Nour | `27-persistence-<yyyymmdd>.png` | PENDING EVIDENCE |
| 9 | Disk snapshot | Storage | Snapshot resource | Nour | `27-disk-snapshot-<yyyymmdd>.png` | PENDING EVIDENCE |
| 10 | Snapshot recovery | Storage | Disk from snapshot, data intact | Nour | `27-snapshot-recovery-<yyyymmdd>.png` | PENDING EVIDENCE |
| 11 | Blob Storage | Storage | Account + private container `lostfound-photos` | Nour/Hana | `27-blob-container-<yyyymmdd>.png` | PENDING EVIDENCE |
| 12 | SAS access | Storage | Short-lived read URL works then expires (signature hidden) | Nour | `27-sas-access-<yyyymmdd>.png` | PENDING EVIDENCE |
| 13 | RBAC | RBAC & CLI | Role assignment (e.g. Storage Blob Data Contributor) with scope | Nour | `27-rbac-<yyyymmdd>.png` | PENDING EVIDENCE |
| 14 | CLI operations | RBAC & CLI | 3+ explained `az` commands, 2+ services | Maryam | `30-cli-operations-<yyyymmdd>.png` | PENDING EVIDENCE |
| 15 | Teardown | Cleanup | `rg-clf-bonus` deleted | Operator | `30-teardown-<yyyymmdd>.png` | PENDING EVIDENCE |

Capture before teardown; evidence cannot be recreated after `az group delete`.
