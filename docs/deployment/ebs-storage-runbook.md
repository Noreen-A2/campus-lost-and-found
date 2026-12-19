# AWS EBS Storage Runbook

**Issue:** #9 — Encrypted EBS data volume, mount, snapshot and restore  
**Owner:** Nour (Identity & Storage)  
**AWS operator:** Noreen  
**Region:** `us-east-1`  
**Availability Zone:** `us-east-1a`

## 1. Purpose

This runbook describes how to create, mount, snapshot, restore, and verify the project's encrypted EBS data volume.

The original data volume must remain untouched during the restore demonstration. The restored volume is mounted separately at `/mnt/data-restore` in read-only mode.

AWS resource creation and cloud execution are performed by Noreen using the shared AWS Academy Learner Lab account.

## 2. Prerequisites

Before starting:

- The EC2 instance must already exist and be running.
- The EC2 instance must be in `us-east-1a`.
- The instance must use the `LabInstanceProfile` instance profile.
- AWS CLI must be configured for the Learner Lab session.
- `jq` must be installed on the machine running the AWS storage scripts.
- The local `infra.env` must contain the correct `INSTANCE_ID`, region, and AZ.
- Never commit `infra.env` or AWS credentials to GitHub.

Copy the example configuration if needed:

```bash
cp infra.env.example infra.env
```

Update the local configuration with the actual resource IDs.

## 3. Create and attach the encrypted EBS volume

Run from the repository root on the AWS operator's machine:

```bash
bash scripts/aws/storage/create-ebs-volume.sh
```

The script creates a 5 GB encrypted gp3 volume in `us-east-1a`, tags it, and attaches it to the configured EC2 instance.

Re-running is safe. If `DATA_VOLUME_ID` is already set in `infra.env` and that volume exists, the script reuses it (attaching it if needed) instead of creating another 5 GB volume. If `DATA_VOLUME_ID` is empty but a `clf-lab-ebs-data` volume already exists, the script stops and prints its ID so you can add it to `infra.env`.

Save the printed volume ID in the local `infra.env`:

```bash
DATA_VOLUME_ID=vol-xxxxxxxx
```

Verify the volume in AWS:

```bash
aws ec2 describe-volumes \
  --volume-ids "$DATA_VOLUME_ID" \
  --region us-east-1 \
  --query 'Volumes[0].[State,Size,VolumeType,Encrypted,AvailabilityZone]'
```

Expected values:

- State: `in-use`
- Size: `5`
- Volume type: `gp3`
- Encrypted: `true`
- Availability Zone: `us-east-1a`

## 4. Format and mount the original volume

The mount script runs on the EC2 instance, not on the operator's local machine.

Make the script available on EC2 through the project's approved file-transfer method. The script does not require `infra.env`.

Run on EC2, replacing the example ID with the actual volume ID:

```bash
sudo bash mount-ebs-volume.sh vol-xxxxxxxx
```

The script:

- Identifies the attached EBS device using its NVMe serial.
- Checks that the device is not already mounted or used as swap.
- Checks for existing filesystem signatures.
- Creates an ext4 filesystem only when no existing filesystem is detected.
- Adds a UUID-based entry to `/etc/fstab`.
- Mounts the volume at `/mnt/data`.
- Creates `/mnt/data/postgres`.

Verify the mount:

```bash
findmnt /mnt/data
ls -la /mnt/data
ls -ld /mnt/data/postgres
```

Verify the persistent mount entry:

```bash
grep -v '^[[:space:]]*#' /etc/fstab
```

The entry should use the filesystem UUID and include `nofail`.

### Verify mount persistence after reboot

After confirming that `/mnt/data` is mounted and the UUID-based `/etc/fstab` entry is correct, reboot the EC2 instance:

```bash
sudo reboot
```

Reconnect to the instance after it becomes available, then run:

```bash
findmnt /mnt/data
ls -ld /mnt/data/postgres
```

Verify that:

- `/mnt/data` is mounted after reboot.
- The mounted source matches the expected EBS filesystem UUID.
- `/mnt/data/postgres` still exists.

If the mount is missing, inspect the boot and mount logs before making changes:

```bash
sudo systemctl status mnt-data.mount
sudo journalctl -b -u mnt-data.mount --no-pager
```

Capture the successful post-reboot verification as project evidence.

Do not run the formatting/mount script again if the volume is already mounted. Verify the existing mount instead.

## 5. Create an encrypted snapshot

After the original volume is attached and mounted, run from the operator's machine:

```bash
bash scripts/aws/storage/create-ebs-snapshot.sh
```

The script checks that the source volume is encrypted and belongs to the project, creates a snapshot, waits for completion, and verifies snapshot encryption.

Save the printed snapshot ID in local `infra.env`:

```bash
DATA_SNAPSHOT_ID=snap-xxxxxxxx
```

Verify the snapshot:

```bash
aws ec2 describe-snapshots \
  --snapshot-ids "$DATA_SNAPSHOT_ID" \
  --region us-east-1 \
  --query 'Snapshots[0].[State,Encrypted,VolumeSize,StartTime]'
```

Expected values:

- State: `completed`
- Encrypted: `true`
- Volume size: `5`

**Consistency note:** An EBS snapshot of a running volume is generally crash-consistent. It is not a substitute for a PostgreSQL logical backup or an application-consistent database backup.

## 6. Restore the snapshot to a separate volume

Run from the operator's machine:

```bash
bash scripts/aws/storage/restore-ebs-snapshot.sh
```

The script:

- Verifies that the source snapshot is completed and encrypted.
- Checks that the target EC2 instance is in the configured AZ.
- Checks that the requested device name `/dev/sdg` is not already in use.
- Creates a new gp3 volume from the snapshot.
- Attaches it using `/dev/sdg`.
- Verifies that the restored volume is encrypted and attached.

Save the printed ID in local `infra.env`:

```bash
RESTORED_VOLUME_ID=vol-xxxxxxxx
```

Verify the restored volume:

```bash
aws ec2 describe-volumes \
  --volume-ids "$RESTORED_VOLUME_ID" \
  --region "$AWS_REGION" \
  --query 'Volumes[0].[State,Encrypted,AvailabilityZone,Attachments[0].InstanceId]'
```

Expected values:

- State: `in-use`
- Encrypted: `true`
- Availability Zone: `us-east-1a`
- Attached instance: the configured EC2 instance ID

**Important:** The restore script does not detach, delete, format, or mount the original volume. It does not format or mount the restored volume either.

## 7. Verify restored data in read-only mode

The restored-volume mount script runs on EC2 and does not require `infra.env`.

Make the script available on EC2 through the project's approved file-transfer method.

Run on EC2, replacing the example ID with the actual restored volume ID:

```bash
sudo bash mount-restored-ebs-volume.sh vol-xxxxxxxx
```

The script identifies the restored NVMe device, checks that it contains an ext4 filesystem, and mounts it at:

```text
/mnt/data-restore
```

The mount uses:

```text
ro,noload
```

This provides read-only access without replaying the ext4 journal.

Inspect the restored contents:

```bash
findmnt /mnt/data-restore
ls -la /mnt/data-restore
ls -la /mnt/data-restore/postgres
```

Verify that the mount options include `ro`.

### Prove PostgreSQL starts on the restored data (test T8)

A file listing is not enough for T8: the database itself must start from the restored copy. Copy `scripts/aws/storage/verify-restored-postgres.sh` to the instance and run it while `/mnt/data-restore` is mounted:

```bash
sudo EXPECT_REPORT_ID=<id of a report created before the snapshot> bash verify-restored-postgres.sh
```

The script copies `/mnt/data-restore/postgres` to a temporary directory (the restored mount stays read-only). It then starts a throwaway `postgres:16-alpine` container on the copy, with no network, no published port and a 256 MB memory limit, and queries the `reports` table. A snapshot of a running database is crash-consistent, so the log shows `database system was not properly shut down; automatic recovery in progress`, then `ready to accept connections`. That is expected, and it is the evidence that crash recovery worked. Expected end: `RESULT: PASS`. The container and the copy are removed automatically; the live database is not touched.

Defaults match `.env.example` (`POSTGRES_USER=lostfound_app`, `POSTGRES_DB=lostfound`); override them with environment variables if the live `.env` differs. `MIN_REPORTS` (default 1) sets the minimum row count.

After verification, unmount the restored volume:

```bash
sudo umount /mnt/data-restore
```

Do not run `mkfs`, filesystem repair commands, or the original volume mount script against the restored volume.

### Remove the restored volume before any reboot

**Do not reboot the instance while the restored volume is attached.** It is a block copy, so its filesystem has the same UUID as the original. The `UUID=...` line in `/etc/fstab` can then match either disk at boot, and the restored copy could be mounted at `/mnt/data` underneath PostgreSQL. The volume also costs money until it is deleted.

As soon as the evidence above is saved, unmount it on the instance (previous step), then on the operator machine:

```bash
bash scripts/aws/storage/cleanup-restored-ebs-volume.sh --unmounted
```

The script only accepts a volume tagged `Name=clf-lab-ebs-restored` and `ManagedBy=script:restore-ebs-snapshot.sh`, and refuses `DATA_VOLUME_ID`. It detaches the copy, deletes it, and leaves the original volume and the snapshot alone. Without `--unmounted` it stops and reminds you to unmount first. Then remove `RESTORED_VOLUME_ID` from `infra.env`.

If a reboot happened by mistake while both were attached, check `findmnt -n -o SOURCE /mnt/data` against the original volume's device (`lsblk -o NAME,SERIAL`) before starting the containers.

## 8. Learner Lab restore restrictions

AWS Academy Learner Lab may restrict certain EC2/EBS API operations depending on the lab policy and current permissions.

If snapshot restoration is denied:

1. Do not repeatedly retry the operation.
2. Keep the original volume and snapshot intact.
3. Capture the exact AWS CLI error message.
4. Record the command that failed and the date/time.
5. Capture a screenshot of the error if required for project evidence.
6. Document the restriction instead of claiming that restore succeeded.

Record the actual result below after Noreen runs the operation:

```text
Restore attempt: [Success / Blocked]

Command:
[Paste the exact command]

Exact AWS error:
[Paste the exact error message, if blocked]

Date and time:
[Record execution date/time]

Evidence:
[Add screenshot path or evidence link]
```

Do not invent an AWS error message or mark the restore as successful without execution evidence.

## 9. Evidence checklist

Noreen should capture the following evidence from the actual Learner Lab environment:

- [ ] Original EBS volume showing 5 GB, gp3, encrypted, and `us-east-1a`.
- [ ] Original volume attached to the EC2 instance.
- [ ] `/mnt/data` mounted successfully.
- [ ] `/mnt/data/postgres` directory exists.
- [ ] UUID-based `/etc/fstab` entry includes `nofail`.
- [ ] `/mnt/data` automatically mounted after EC2 reboot, with `/mnt/data/postgres` present.
- [ ] Snapshot state is `completed` and encryption is enabled.
- [ ] Restored volume created from the snapshot and encryption verified.
- [ ] Restored volume attached to the same EC2 instance.
- [ ] Restored filesystem mounted read-only at `/mnt/data-restore`, with contents inspected.
- [ ] `verify-restored-postgres.sh` output: crash-recovery log lines, report count, `RESULT: PASS` (T8).
- [ ] `cleanup-restored-ebs-volume.sh` output: restored volume detached and deleted.
- [ ] If restore is blocked, exact error and screenshot are recorded instead.

## 10. Safety and cleanup

- Never delete the original EBS volume as part of the restore demonstration.
- Never format the restored volume.
- Never mount the restored volume over `/mnt/data`.
- Do not detach the original volume during verification.
- Unmount `/mnt/data-restore` after inspection.
- Never reboot while the restored volume is attached (same filesystem UUID as the original); run `cleanup-restored-ebs-volume.sh` first.
- Delete the restored volume with `cleanup-restored-ebs-volume.sh` as soon as the restore evidence is saved; keep the snapshot until Noreen confirms evidence collection is complete (`aws-teardown.sh` removes it).
- After the S3 tests' output is saved, run `bash scripts/aws/storage/cleanup-s3-test-objects.sh` to remove every version under `reports/test/`.
- Any cleanup must be coordinated with the AWS operator.

## 11. PostgreSQL S3 backup/restore prerequisites on EC2

The backup and restore scripts in `scripts/aws/ops/` run from the project repository on the EC2 host. They use the EC2 instance profile for AWS access; do not configure or copy personal AWS access keys onto EC2.

Install the required tools on the Ubuntu EC2 instance:

```bash
sudo apt-get update
sudo apt-get install -y curl jq unzip
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
unzip -q /tmp/awscliv2.zip -d /tmp
sudo /tmp/aws/install
rm -rf /tmp/aws /tmp/awscliv2.zip
```

Verify the tools and the instance role:

```bash
aws --version
jq --version
curl --version
docker compose version
aws sts get-caller-identity
```

The final command must identify the EC2 instance role supplied by `LabInstanceProfile`. If it fails, ask Noreen to check the instance profile and its S3 permissions; do not run `aws configure` with personal credentials.

From the repository root on EC2, create the local configuration:

```bash
cp infra.env.example infra.env
chmod 600 infra.env
```

Set only the required values in this EC2-local file:

```bash
AWS_REGION=us-east-1
S3_BUCKET_NAME=<the existing project S3 bucket>
S3_BACKUP_PREFIX=backups/
```

The instance role must be allowed to list the `backups/` prefix and read/write backup objects in the project bucket. Keep `infra.env` untracked; never commit it or any AWS credentials. Do not run the live backup/restore or the T8-B data-loss test without Noreen's coordination.

