# storage/ — EBS and S3

**Owner:** Nour (Identity & Storage) · **Milestone:** M1, M3

| Folder | Content |
|--------|---------|
| `ebs/` | Create/attach 5 GB encrypted gp3 volume, format ext4, mount at `/mnt/data` via UUID in `/etc/fstab`, create `/mnt/data/postgres`, snapshot and restore runbook |
| `s3/` | Bucket configuration as JSON/CLI: Block Public Access, versioning, SSE-S3 default encryption, TLS-only bucket policy, lifecycle (noncurrent versions expire after 30 days), presigned URL demo |

Bucket name: `clf-<env>-photos-<account-id>` (see `docs/conventions/aws-naming.md`).
