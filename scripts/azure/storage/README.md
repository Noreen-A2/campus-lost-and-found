# Azure storage and RBAC — Nour (#27)

**Owner:** Nour (Identity & Storage) · **Run by:** the Azure Operator in `rg-clf-bonus` · **Evidence:** `docs/evidence/azure/`

These scripts are the Azure counterparts of `scripts/aws/storage/`. They assume Jana's `scripts/azure/network/` has already created the resource group, VNet, NSG and the Ubuntu 24.04 VM `vm-clf-app`.

**Status:** written and tested offline (loop-device disks and a fake `az` CLI). Nothing has been run in Azure yet, so no live result is claimed here.

## Settings (`infra.env`, never committed)

Uses the names already in `infra.env.example`. Add the last four lines only if you need values other than the defaults.

```bash
AZ_SUBSCRIPTION_ID=...            # required
AZ_LOCATION=...                   # required, same region as the VM
AZ_RESOURCE_GROUP=rg-clf-bonus
AZ_VM_NAME=vm-clf-app
AZ_DATA_DISK_NAME=disk-clf-data
AZ_DATA_DISK_GB=5
AZ_STORAGE_ACCOUNT=stclf<suffix>  # globally unique, lowercase letters/digits
AZ_STORAGE_CONTAINER=lostfound-photos
# optional (defaults shown)
AZ_DATA_DISK_SKU=StandardSSD_LRS
AZ_DATA_DISK_LUN=0
AZ_RESTORE_DISK_LUN=1
AZ_SAS_MINUTES=2
```

`02-snapshot-data-disk.sh` prints `AZ_DATA_SNAPSHOT_NAME=...`; paste it into `infra.env` before step 5.

## Run order

| # | Where | Command | Proves |
|---|---|---|---|
| 1 | Operator | `bash scripts/azure/storage/01-create-data-disk.sh` | 5 GiB Managed Disk, encrypted at rest, attached at LUN 0 |
| 2 | VM | `sudo bash mount-data-disk.sh 0` | ext4 at `/mnt/data` by UUID with `nofail`; `/mnt/data/postgres` exists |
| 3 | VM | `sudo reboot`, then `findmnt /mnt/data` | Mount survives a reboot |
| 4 | VM | `echo "recovery-marker $(date -u +%Y%m%dT%H%M%SZ)" \| sudo tee /mnt/data/recovery-marker.txt && sync` | Known data to recover |
| 5 | Operator | `bash scripts/azure/storage/02-snapshot-data-disk.sh` | Incremental snapshot `snap-clf-data-<yyyymmddhhmm>`, complete and encrypted |
| 6 | Operator | `bash scripts/azure/storage/03-restore-data-disk.sh` | New disk `disk-clf-data-restored` from the snapshot, attached at LUN 1; original untouched |
| 7 | VM | `sudo bash mount-restored-data-disk.sh 1` | Restored disk mounted read-only at `/mnt/data-restore`; `PASS: marker matches the live disk.` |
| 7b | VM | `sudo bash verify-restored-postgres.sh` | PostgreSQL 16 starts on a copy of the restored data (crash recovery shown) and the `reports` table is readable; `RESULT: PASS` |
| 7c | VM, then operator | `sudo umount /mnt/data-restore`, then `bash scripts/azure/storage/07-cleanup-restored-disk.sh --unmounted` | Restored disk detached and deleted **before any reboot**; original disk and snapshot untouched |
| 8 | Operator | `bash scripts/azure/storage/04-create-storage-account.sh` | HTTPS-only, TLS 1.2, no public blob access, versioning, 30-day version expiry, private container |
| 9 | Operator | `bash scripts/azure/storage/05-test-blob-sas.sh` | Same-key versions; anonymous refused; read-only SAS works; HTTP refused; SAS expires (403) |
| 10 | Operator | `bash scripts/azure/storage/06-assign-rbac.sh` | VM managed identity has **only** Storage Blob Data Contributor on the container |
| 11 | VM | `bash test-rbac-on-vm.sh <storage-account> lostfound-photos` | Identity can write, read and list in the container; listing or creating containers is denied (403) |

To copy the VM-side scripts (the PostgreSQL check is shared with AWS):

```bash
scp scripts/azure/storage/{mount-data-disk,mount-restored-data-disk,test-rbac-on-vm}.sh scripts/aws/storage/verify-restored-postgres.sh azureuser@<vm-ip>:~
```

Steps 2, 7, 7b and 11 run on the VM and need no `infra.env`. Step 11 uses only `curl` and `python3` (already on Ubuntu 24.04), with no Azure CLI and no keys.

Step 7c is the only manual cleanup. Do not detach or delete anything else yourself. `az group delete` (Maryam's `azure-teardown.sh`) removes every resource in `rg-clf-bonus` at the end.

## Evidence checklist (`docs/evidence/azure/`)

- [ ] `az disk show` table: 5 GiB, `EncryptionAtRestWithPlatformKey`, attached
- [ ] `findmnt /mnt/data` before and after reboot, `grep /mnt/data /etc/fstab`
- [ ] Snapshot table (incremental, `Succeeded`, encrypted) and restored disk at LUN 1
- [ ] `mount-restored-data-disk.sh` output with the matching marker
- [ ] `verify-restored-postgres.sh` output (recovery log lines, report count, `RESULT: PASS`)
- [ ] `07-cleanup-restored-disk.sh` output
- [ ] `04-create-storage-account.sh` final table and `05-test-blob-sas.sh` output (SAS signature is already redacted)
- [ ] `06-assign-rbac.sh` role assignment table (container scope only)
- [ ] `test-rbac-on-vm.sh` output with the two `403` denials
- [ ] If Azure for Students blocks any step: the exact command, error and time. Never invent a result.

## Points to know before running

- **Encryption.** Managed disks, snapshots and storage accounts are always encrypted at rest with Microsoft-managed keys. The scripts check this but cannot turn it off. On AWS the same thing needed an explicit `--encrypted` flag.
- **Never reboot with the restored disk attached.** It is a copy, so its filesystem has the same UUID as `disk-clf-data`, and the `/etc/fstab` entry could mount the copy at `/mnt/data` at boot. Run step 7c first. It also stops the restored disk's cost.
- **Device names.** Azure exposes data disks by LUN under `/dev/disk/azure/...`. The mount scripts use that, never `/dev/sdc`, because `sdX` letters can change between boots.
- **`/mnt` is often the temporary disk.** On sizes with a local temp disk (e.g. `Standard_B1s`), Ubuntu mounts it at `/mnt`, and it is wiped when the VM is deallocated. `/mnt/data` is mounted on top of it from the Managed Disk, so the data is safe, but always confirm with `findmnt /mnt/data` that the Managed Disk is mounted before starting PostgreSQL.
- **SAS versus key.** `05-test-blob-sas.sh` reads the account key only inside the script (never printed) to sign a *service SAS*, the same kind Hana's `AzureBlobStorage` adapter makes from the connection string. `06-assign-rbac.sh` sets up the keyless alternative (managed identity + RBAC). See `docs/iam/azure-rbac.md`.
- **RBAC delay.** A new role assignment can take a few minutes to apply. A `403` from step 11 right after step 10 is normal: wait and run it again.
