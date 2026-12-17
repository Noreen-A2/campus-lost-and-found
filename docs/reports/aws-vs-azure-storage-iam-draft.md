# AWS vs Azure: Storage, and IAM vs RBAC (first draft)

**Authors:** Nour (Identity & Storage) · **Issue:** #44 (co-owner with Jana) · **Final edit:** Noreen (#25) · **Formatting/screenshots:** Jowairya (#31)

Draft sections for the 4–6 page comparative report. Jana drafts compute, networking/security and ease of deployment separately. Observations marked **[built]** come from writing and testing the scripts in `scripts/aws/storage/` and `scripts/azure/storage/`. Cells marked **[live: pending]** must be filled from the AWS Sync 1 and Azure Sync runs before the final edit. Do not replace them with assumptions.

---

## 1. Storage

### 1.1 What each cloud used

| Need | AWS (core) | Azure (bonus) |
|---|---|---|
| PostgreSQL data that survives container and VM replacement | EBS gp3, 5 GiB, `us-east-1a`, ext4 at `/mnt/data` | Managed Disk `StandardSSD_LRS`, 5 GiB, ext4 at `/mnt/data` |
| Point-in-time copy of that disk | EBS snapshot (stored in S3 by AWS) | Incremental managed-disk snapshot |
| Report photos | S3 bucket `clf-lab-photos-<account-id>` | Storage Account `stclf<suffix>`, container `lostfound-photos` |
| Temporary access to one photo | S3 presigned URL (SigV4) | Blob SAS URL |
| Old photo versions | S3 versioning + 30-day noncurrent-version expiry | Blob versioning + lifecycle rule deleting versions after 30 days |

### 1.2 Block storage observations

- **Encryption is opt-in on AWS and always on in Azure. [built]** `create-ebs-volume.sh` must pass `--encrypted` (and the snapshot and restore scripts check the flag again). Azure Managed Disks and snapshots report `EncryptionAtRestWithPlatformKey` without any flag. Our Azure scripts can only *verify* encryption, not enable it.
- **Finding the disk inside the OS works differently. [built]** On Nitro EC2 the EBS volume appears as an NVMe device whose serial number contains the volume ID, so `mount-ebs-volume.sh` matches `vol-…` to `/dev/nvmeXn1`. On Azure the disk is identified by its **LUN**, through udev symlinks (`/dev/disk/azure/scsi1/lun0` or `/dev/disk/azure/data/by-lun/0`). Both designs avoid `/dev/sdX` names, which can change between boots.
- **`/mnt` is not empty on Azure. [built]** Ubuntu on Azure sizes with a local temporary disk (e.g. `Standard_B1s`) mounts that disk at `/mnt`, and it is wiped on deallocation. Our required path `/mnt/data` therefore sits *on top of* the temp disk. Systemd orders the mounts correctly, but the operator must check with `findmnt /mnt/data` that the Managed Disk is mounted before starting PostgreSQL. AWS has no equivalent trap.
- **Persistent mount. [built]** Both use a UUID entry in `/etc/fstab` with `nofail`. While testing on loop devices we found the new `/dev/disk/by-uuid` link only appears after udev settles, so both mount scripts now run `udevadm settle` after `mkfs` before verifying fstab.
- **Snapshots. [built]** EBS snapshots are incremental by design. On Azure, incremental snapshots must be requested (`--incremental true`), are cheaper than full ones, and copy in the background. `02-snapshot-data-disk.sh` waits for `completionPercent` to reach 100 before a disk can be created from it.
- **Restore model is the same. [built]** Both restore to a *new* disk in the same zone/region, attach it next to the original, and mount it read-only (`ro,noload`) at `/mnt/data-restore`. The restored ext4 has the same UUID as the original, so it must be mounted by device path, never by UUID. For the same reason the copy must be detached and deleted before any reboot: otherwise the `UUID=` entry in `/etc/fstab` may mount the copy at `/mnt/data` (raised in review; `cleanup-restored-ebs-volume.sh` / `07-cleanup-restored-disk.sh`).
- **Recovery is proven with the database, not only files. [built]** `verify-restored-postgres.sh` starts PostgreSQL 16 on a copy of the restored data on either cloud. In a local test with a copy taken while PostgreSQL was running, the log showed `database system was not properly shut down; automatic recovery in progress`, followed by `ready to accept connections`, and all rows were present. This is exactly the crash-consistent behaviour expected from a live snapshot.
- **Crash consistency. [built]** Neither snapshot is application-consistent for a running PostgreSQL. That is why the AWS design also keeps a `pg_dump` in S3 (Maryam's scripts).
- Restore time, snapshot size and any Learner Lab or Azure for Students restriction: **[live: pending]** (record from `restore-ebs-snapshot.sh` / `03-restore-data-disk.sh` output).

### 1.3 Object storage observations

- **Hardening takes five API calls on AWS and one create call on Azure. [built]** `create-s3-bucket.sh` needs separate calls for Block Public Access, versioning, encryption, the TLS-only bucket policy and the lifecycle rule. `04-create-storage-account.sh` sets HTTPS-only, minimum TLS 1.2 and "no public blob access" as flags at creation. Versioning and lifecycle are still separate calls.
- **TLS-only is a policy on AWS and a setting on Azure. [built]** S3 denies plain HTTP through a bucket-policy `Deny` on `aws:SecureTransport=false`. Azure refuses HTTP at the account (`--https-only true`). Testing the S3 rule needed care: an *anonymous* HTTP request is refused even without the policy, so it proves nothing. `test-s3-security.sh` now sends the **same signed request** over HTTPS (200) and HTTP (403). The Azure test does the same with the SAS URL.
- **Containers are part of the account on Azure. [built]** An S3 bucket is the unit of policy. In Azure the storage account carries the security settings and keys, and a container is a sub-resource. We created it through the management plane (`az storage container-rm`) so the operator needed no data-plane role just to create it.
- **Temporary links. [built]** A presigned URL inherits the permissions of whoever signed it (LabRole), and the Lab's 4-hour sessions limit its lifetime. That is why the app proxies photos instead. A SAS signed with the account key is independent of any identity and is valid until it expires, unless the key is rotated. Both are read-only, single-object and short-lived (60–120 s) in our tests.
- Anonymous status code (`403` on S3, `404`/`409` on Azure), HTTP refusal code (`403 AccessDenied` vs `400`) and expiry behaviour: **[live: pending]** (capture from `test-s3-security.sh`, `test-presigned-url.sh`, `05-test-blob-sas.sh`).

---

## 2. IAM vs RBAC

### 2.1 Design

| | AWS | Azure |
|---|---|---|
| Server identity | `LabInstanceProfile` → `LabRole` (fixed by AWS Academy) | VM system-assigned managed identity |
| Permissions | LabRole as given; `least-privilege-policy.json` documents what we would use outside the lab | Storage Blob Data Contributor on the `lostfound-photos` container only |
| Where credentials come from | IMDSv2, hop limit 2 so containers can reach it | Azure IMDS token endpoint |
| Static keys in the design | None | Account key, if the app uses `AZURE_STORAGE_CONNECTION_STRING` (see 2.2) |
| Denied-action proof | `test-denied-iam.sh`: `iam:CreateUser` → `AccessDenied` | `test-rbac-on-vm.sh`: list or create containers → 403 |
| Zero-key proof | `test-labrole-s3-access.sh`: no keys on disk/env, IMDSv1 rejected, caller `assumed-role/LabRole`, put/get OK | `test-rbac-on-vm.sh` uses only the managed-identity token |

### 2.2 Observations

- **On AWS we could only document least privilege; on Azure we could build it. [built]** The Learner Lab forbids creating roles and policies, so the narrow S3 policy stays a document. In Azure for Students the operator is subscription Owner and can create the exact container-scoped assignment.
- **Policy documents vs roles + scopes. [built]** AWS needed a JSON document listing actions, resources and conditions (down to the `reports/*` prefix). Azure needed one command: a built-in role and a scope in the resource hierarchy (subscription → resource group → account → container). The trade-off: Azure's narrowest practical data scope is the container, not a key prefix.
- **Two planes in Azure. [built]** Azure separates the *control plane* (manage the account, list its keys) from the *data plane* (read and write blobs). A subscription Owner cannot read blobs with its own sign-in until it also has a data role, yet can still fetch the account keys. AWS has a single IAM language where `s3:GetObject` and `s3:PutBucketPolicy` sit side by side.
- **Allow-only vs explicit deny. [built]** AWS policies can `Deny` (our TLS-only rule). Azure RBAC assignments only allow. Equivalent restrictions come from resource settings (HTTPS-only, no public access) or separate deny assignments that students cannot create.
- **Keys are the main least-privilege risk on Azure. [built]** Shared-key access is on by default, and a connection string grants full access to every container in the account. AWS's design never needed a long-term key. Switching the Azure adapter to the managed identity (`DefaultAzureCredential`) would remove this gap; that is Hana's decision in #28.
- **Propagation. [built]** A fresh managed identity sometimes cannot be assigned a role for a short time, so `06-assign-rbac.sh` retries. New role assignments can take minutes to take effect, so a first `403` from `test-rbac-on-vm.sh` is expected.
- Actual propagation delay and any restriction met in Azure for Students: **[live: pending]**.

---

## 3. Evidence to attach

| Claim | Evidence file (to be added) |
|---|---|
| EBS volume and snapshot encrypted; restore result or exact block error | `docs/evidence/aws/9-ebs-*.txt` |
| S3 private, versioned, TLS-only; presigned URL expiry | `docs/evidence/aws/8-s3-*.txt` |
| `iam:CreateUser` denied; zero-key S3 access | `docs/evidence/aws/7-*.txt` |
| Managed Disk recovery with matching marker | `docs/evidence/azure/27-disk-*.txt` |
| Blob private, HTTPS-only, SAS expiry | `docs/evidence/azure/27-blob-sas-*.txt` |
| Container-scoped RBAC with 403 denials | `docs/evidence/azure/27-rbac-*.txt` |
