# Cloud resource naming and tagging convention (AWS and Azure)

**Owner:** Noreen (Solution Architect). Applies to every cloud resource the team creates. Scripts build names from `infra.env` values; never hard-code them.

## 1. AWS

### Pattern

```
clf-<env>-<component>[-<qualifier>]
```

| Part | Meaning | Values |
|------|---------|--------|
| `clf` | Project prefix (Campus Lost and Found) | fixed (`PROJECT` in `infra.env`) |
| `<env>` | Environment | `lab` (the single Learner Lab account); `test` for short-lived experiments |
| `<component>` | Resource role | see table |
| `<qualifier>` | Optional AZ, date, account ID | `use1a`, `20261215T1400`, `123456789012` |

Lowercase letters, digits and hyphens only; at most 63 characters; never secrets, student IDs or personal data.

| Resource | Name (or `Name` tag) | Example |
|----------|----------------------|---------|
| VPC | `clf-<env>-vpc` | `clf-lab-vpc` |
| Public subnet | `clf-<env>-subnet-public-use1a` | `clf-lab-subnet-public-use1a` |
| Private subnet | `clf-<env>-subnet-private-use1a` | `clf-lab-subnet-private-use1a` |
| Internet Gateway | `clf-<env>-igw` | `clf-lab-igw` |
| Public route table | `clf-<env>-rtb-public` | `clf-lab-rtb-public` |
| Private route table | `clf-<env>-rtb-private` | `clf-lab-rtb-private` |
| Security group | `clf-<env>-sg-web` | `clf-lab-sg-web` |
| S3 Gateway Endpoint | `clf-<env>-vpce-s3` | `clf-lab-vpce-s3` |
| EC2 instance | `clf-<env>-ec2-app` | `clf-lab-ec2-app` |
| Key pair | `clf-<env>-key` | `clf-lab-key` |
| Root volume | `clf-<env>-ebs-root` | `clf-lab-ebs-root` |
| Data volume | `clf-<env>-ebs-data` | `clf-lab-ebs-data` |
| Snapshot | `clf-<env>-snap-data-<yyyymmddThhmm>` | `clf-lab-snap-data-20261220T1400` |
| S3 bucket | `clf-<env>-photos-<account-id>` | `clf-lab-photos-123456789012` |
| DB dump object | `backups/db-<yyyymmddThhmmssZ>.sql` | `backups/db-20261220T140000Z.sql` |

### Required AWS tags

| Key | Value |
|-----|-------|
| `Name` | name above |
| `Project` | `campus-lost-and-found` |
| `Course` | `CSE363` |
| `Environment` | `lab` |
| `Component` | `network`, `compute`, `storage`, `backup`, `app`, `mcp` |
| `Author` | GitHub handle of the script author (e.g. `jana111444`) |
| `Operator` | `noreen` |
| `ManagedBy` | `script:<script-name>` |
| `Teardown` | `true` |

`aws-teardown.sh` and the final audit find all project resources with:

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=campus-lost-and-found
```

## 2. Azure (bonus)

Follows Microsoft Cloud Adoption Framework abbreviations: `<type>-clf[-<qualifier>]`.

| Resource | Name | Notes |
|----------|------|-------|
| Resource group | `rg-clf-bonus` | Everything lives here; `az group delete` removes it all |
| Virtual network | `vnet-clf` | `10.0.0.0/16` |
| Public subnet | `snet-clf-public` | `10.0.1.0/24` |
| Private subnet | `snet-clf-private` | `10.0.2.0/24` |
| Network security group | `nsg-clf-web` | HTTP/HTTPS + admin /32 SSH |
| Public IP | `pip-clf-vm` | Basic/Standard per subscription |
| NIC | `nic-clf-vm` | |
| Virtual machine | `vm-clf-app` | Ubuntu 24.04 |
| Data disk | `disk-clf-data` | Mounted at `/mnt/data` |
| Disk snapshot | `snap-clf-data-<yyyymmddhhmm>` | |
| Storage account | `stclf<suffix>` | 3–24 lowercase letters/digits, globally unique, e.g. `stclf7k2m` |
| Blob container | `lostfound-photos` | Private access |

### Required Azure tags

`project=campus-lost-and-found`, `course=CSE363`, `environment=bonus`, `owner=<azure-operator>`, `teardown=true`.

## 3. Repository names

| Item | Convention |
|------|-----------|
| Scripts | `<verb>-<object>.sh` in the right `scripts/` folder, e.g. `scripts/aws/ops/ebs-snapshot.sh` |
| Evidence | `docs/evidence/<cloud>/<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>` |
| ADRs | `docs/architecture/decisions/ADR-<nnn>-<title>.md` |
