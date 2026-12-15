# AWS resource naming and tagging convention

**Owner:** Solution Architect (Noreen). Applies to every AWS resource the team creates, in any Learner Lab or in a shared account.

## 1. Pattern

```
clf-<env>-<component>[-<qualifier>]
```

| Part | Meaning | Allowed values |
|------|---------|----------------|
| `clf` | Project prefix (Campus Lost and Found) | fixed |
| `<env>` | Environment | `shared` (shared or integration environment), `dev-<member>` (personal Learner Lab, e.g. `dev-jana`), `test` (short-lived test runs) |
| `<component>` | What it is | see table below |
| `<qualifier>` | Optional: AZ, sequence, date, account ID | e.g. `use1a`, `01`, `20261215` |

Rules:

- Lowercase letters, digits and hyphens only; no spaces or underscores (S3 and many tags reject them).
- Keep names under 63 characters (S3 limit).
- Member names in `dev-<member>` use first names in lowercase: `noreen`, `jana`, `nour`, `hana`, `ali`, `maryam`, `jowairya`.
- Never put secrets, student IDs or personal data in names.
- Because environments can live in different accounts, **scripts derive names from `ENV_NAME`** and never hard-code them.

## 2. Resource names

| Resource | Name / Name tag | Example (`env = shared`) |
|----------|-----------------|--------------------------|
| VPC | `clf-<env>-vpc` | `clf-shared-vpc` |
| Public subnet | `clf-<env>-subnet-public-<az>` | `clf-shared-subnet-public-use1a` |
| Internet Gateway | `clf-<env>-igw` | `clf-shared-igw` |
| Route table (public) | `clf-<env>-rtb-public` | `clf-shared-rtb-public` |
| Security group (web) | `clf-<env>-sg-web` | `clf-shared-sg-web` |
| S3 gateway endpoint | `clf-<env>-vpce-s3` | `clf-shared-vpce-s3` |
| EC2 instance | `clf-<env>-ec2-app` | `clf-shared-ec2-app` |
| Key pair | `clf-<env>-key-<member>` | `clf-shared-key-jana` |
| EBS root volume | `clf-<env>-ebs-root` | `clf-shared-ebs-root` |
| EBS data volume | `clf-<env>-ebs-data` | `clf-shared-ebs-data` |
| EBS snapshot | `clf-<env>-snap-data-<yyyymmddThhmm>` | `clf-shared-snap-data-20261215T1400` |
| S3 bucket (photos + backups) | `clf-<env>-photos-<account-id>` | `clf-shared-photos-123456789012` |
| Docker images | `clf-app:<git-sha>` / `clf-app:latest` | `clf-app:3f2a1c9` |
| Compose project | `clf` | `clf` |
| Containers | `clf-app`, `clf-db` | |
| IAM | **Not created**: use `LabRole` / `LabInstanceProfile` | |

The account ID suffix on the bucket keeps names globally unique across seven Learner Lab accounts. In the bucket name only, `dev-<member>` stays as-is, for example `clf-dev-nour-photos-123456789012`.

## 3. Required tags

Apply to every resource that supports tags (use `--tag-specifications` at creation time).

| Key | Value | Example |
|-----|-------|---------|
| `Name` | Name from section 2 | `clf-shared-ec2-app` |
| `Project` | `campus-lost-and-found` | |
| `Course` | `CSE363` | |
| `Environment` | `<env>` | `shared`, `dev-jana` |
| `Component` | `network`, `compute`, `storage`, `iam`, `app`, `backup` | `compute` |
| `Owner` | Responsible member's first name | `jana` |
| `ManagedBy` | `aws-cli` / `script:<name>` / `console` | `script:restart.sh` |
| `Teardown` | `true` (delete at end of project) | `true` |

Tags let the automation and teardown scripts find every project resource with:

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=campus-lost-and-found
```

## 4. Local and Git names

| Item | Convention |
|------|-----------|
| Script files | `scripts/<verb>-<object>.sh`, e.g. `scripts/check-status.sh`, `scripts/backup-db.sh` |
| Evidence files | `tests/verification/evidence/T<n>-<short-name>-<yyyymmdd>.<ext>` |
| ADR files | `docs/architecture/decisions/ADR-<nnn>-<title>.md` |
