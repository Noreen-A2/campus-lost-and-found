# Deployment strategy

**Owners:** Solution Architect (Noreen) with Jana (compute and network), Ali (Docker) and Maryam (automation).

**Status:** Draft. The environment model is still open (see decision D-1).

## 1. Context

- Each of the seven team members has a **separate AWS Academy Learner Lab** account.
- Learner Lab sessions last **4 hours**; EC2 stops at session end and gets a **new public IP** on restart.
- Learner Lab blocks creating custom IAM roles and policies; `LabRole` / `LabInstanceProfile` is used.
- The team is exploring whether a **shared AWS environment** is possible. The deployment must work either way.

## 2. Environment models

### Model A: Per-member labs with one integration lab (default now)

| Environment | Account | Purpose |
|-------------|---------|---------|
| `local` | Laptop (Docker Desktop) | App and Compose development, no AWS needed except optional S3 |
| `dev-<member>` | Each member's own lab | Build and test their own area (e.g. Jana tests the VPC in `dev-jana`) |
| `shared` | One designated **integration lab** (owner to be decided) | The full stack for demos, T1–T8, snapshots, cost evidence |

How the integration lab is operated: the lab owner starts the lab, runs the scripts from this repo and shares only the **public URL** (and, for SSH, adds teammates' public keys to the instance; never share lab credentials or AWS CLI keys).

### Model B: Shared environment (if approved by the instructor)

One account hosts `shared`. Members operate it through the same scripts. Nothing in the code changes: only `ENV_NAME`, the account ID and the bucket name in `.env` and script variables.

### Decision D-1 (open): which model

| Option | Pros | Cons |
|--------|------|------|
| A | Works now; everyone practises AWS; isolated mistakes | Resources duplicated; final evidence must come from one lab |
| B | Single source of truth; one cost tracker | Depends on instructor approval and access sharing rules |

Record the decision in `docs/architecture/decisions/` when made.

## 3. Portability rules (apply to both models)

1. All infrastructure is created by scripts or documented CLI commands in this repo, never only in the console.
2. No account ID, IP, AMI ID or resource ID is hard-coded; scripts look them up by **tags** and `ENV_NAME`.
3. Credentials come only from `LabRole` (on EC2) or the member's own lab CLI session (on a laptop). Nothing is committed.
4. Each script is idempotent where possible (safe to run twice).
5. Every resource carries the tags in [aws-naming.md](../conventions/aws-naming.md) so teardown can find it.

## 4. Deployment order

| Step | Action | Owner | Evidence |
|------|--------|-------|----------|
| 1 | Create VPC, public subnet (us-east-1a), IGW, route table, security group | Jana | IDs, route table output, SG rules |
| 2 | Create and harden S3 bucket (BPA, versioning, encryption, TLS-only, lifecycle) | Nour | `get-bucket-*` outputs |
| 3 | Launch EC2 (Ubuntu 24.04, t3.micro, IMDSv2 hop limit 2, encrypted root, LabInstanceProfile) | Jana | `describe-instances` output |
| 4 | Create, attach, format and mount encrypted 5 GB gp3 data volume at `/mnt/data` | Nour | `lsblk`, `df -h`, `/etc/fstab` |
| 5 | Install Docker Engine and Compose plugin, clone repo, create `.env` on the instance | Ali | `docker version`, `docker compose version` |
| 6 | `docker compose up -d --build`; check health | Ali | `docker compose ps` showing healthy |
| 7 | Boundary tests (80 allowed; 5432 and unlisted ports blocked) | Jana | test output |
| 8 | Functional tests T1–T8 | Jowairya (with all) | test log |
| 9 | Backups: EBS snapshot + `pg_dump` to S3; restore test | Nour + Maryam | snapshot ID, S3 object, restore log |
| 10 | Restart routine after lab reset (start EC2, get new IP, check health) | Maryam | script output |
| 11 | Teardown checklist | Maryam | empty resource listing |

## 5. Restart routine after a lab reset

1. Start the lab, then the instance (`scripts/start-instance.sh`).
2. Get the new public IP (`scripts/get-public-ip.sh`).
3. Confirm `/mnt/data` is mounted and containers are healthy (`scripts/check-status.sh`).
4. Open `http://<new-ip>/healthz`.

## 6. Teardown checklist (summary)

- [ ] Final `pg_dump` saved where the team needs it
- [ ] EC2 instance terminated
- [ ] Unattached EBS volumes deleted
- [ ] EBS snapshots deleted
- [ ] S3 objects **and all versions and delete markers** removed, then bucket deleted
- [ ] VPC endpoint, security group, route table, IGW, subnet, VPC deleted
- [ ] Tag search returns no `Project=campus-lost-and-found` resources
