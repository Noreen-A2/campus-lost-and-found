# ADR-001: Storage Architecture — EBS vs S3

- **Status:** Accepted
- **Date:** 2026-12-19
- **Decision owner:** Noreen, Solution Architect

## Context

Campus Lost & Found requires persistent relational database
storage, photo storage and recoverable database backups.

The deployment uses a single EC2 instance under AWS Academy
Learner Lab constraints.

## Options considered

| Option | Pros | Cons |
|---|---|---|
| EBS only | Filesystem access, suitable for PostgreSQL, low complexity | Photos consume disk space; no native S3 object versioning |
| S3 only | Object versioning, managed object storage and temporary access | Not a suitable direct replacement for PostgreSQL block storage |
| EBS + S3 | Separates database and object storage responsibilities | Requires two storage services and separate recovery workflows |

## Decision

Use an encrypted 5 GiB gp3 EBS volume mounted at /mnt/data
for PostgreSQL persistence.

Use a private S3 bucket for photographs and logical SQL backups.

Enable S3 Versioning, SSE-S3, Block Public Access, TLS-only
requests and 30-day noncurrent-version expiration.

## Consequences

- PostgreSQL survives container recreation and EC2 stop/start.
- Photos have independent object-version histories.
- Storage access uses temporary LabRole credentials.
- EBS snapshots provide block-level recovery.
- SQL dumps stored on S3 provide logical database recovery.
- The operator must manage backup schedules and retention.
- A single EC2 instance remains a compute failure point.
- Database backups and photo versions have separate recovery
  lifecycles; they are not an atomic cross-service backup.

## Implementation evidence

- T4: replacing a photograph created another S3 object version.
- T8-A: snapshot recovery verified in 94 seconds, recovering
  seven reports and the expected marker.
- T8-B: restored all 15 backed-up reports and verified
  application health in 6 seconds from restore start.
- Both recovery tests passed.

## References

1. AWS, Amazon EBS volumes:
   https://docs.aws.amazon.com/ebs/latest/userguide/ebs-volumes.html
2. AWS, Amazon EBS snapshots:
   https://docs.aws.amazon.com/ebs/latest/userguide/ebs-snapshots.html
3. AWS, Amazon S3 Versioning:
   https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html

References accessed 2026-12-19.
