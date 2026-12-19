# Campus Lost and Found — Core Technical Report

**Course:** CSE363 Cloud Computing
**University:** Alamein International University
**Date:** 2026-12-19
**Framework:** FastAPI
**Status:** Live implementation verified; final review pending.

## 1. Project objectives

Develop and deploy a campus lost-and-found web application
on AWS Academy Learner Lab, demonstrating cloud networking,
compute, containerization, identity, storage, security,
automation and disaster recovery.

## 2. Problem definition

Campus lost-and-found announcements are often fragmented.
The application provides a searchable report system with
photo upload, edit-code authorization and coordinator closure.

## 3. Architecture

![Core AWS Architecture](../architecture/core-aws-architecture.png)

The deployment operates in us-east-1, using a single EC2
instance and two Docker containers.

See [workflow mapping](../architecture/workflow-mapping.md)
for detailed application and cloud interactions.

## 4. AWS infrastructure

| Resource | Actual configuration |
|---|---|
| Region | us-east-1 |
| Availability Zone | us-east-1a |
| VPC | 10.0.0.0/16 |
| Public subnet | 10.0.1.0/24 |
| Private subnet | 10.0.2.0/24 |
| EC2 | t3.micro |
| Operating system | Ubuntu 24.04 |
| Root volume | Encrypted gp3, 16 GiB |
| Data volume | Encrypted gp3, 5 GiB |
| Internet Gateway | Attached |
| NAT Gateway | None observed |
| Elastic IP | None observed |
| S3 Gateway Endpoint | None deployed |

The private subnet is reserved for future expansion.
The public subnet hosts the application.

Infrastructure scripts were executed by Noreen in the
shared Learner Lab account.

## 5. Application implementation

FastAPI, Uvicorn, Jinja2 and SQLAlchemy implement the web
application. ADR-004 documents the move from Flask in
the original proposal to FastAPI.

Features verified:

- Report submission and detail pages.
- Keyword, location, type and status search filters.
- JPEG/PNG photo upload with a 5 MiB limit.
- Photo replacement and S3 version history.
- Edit-code and coordinator-code authorization.
- Marking reports as claimed.
- Application and database health checking.

The redesigned UI was deployed and regression-tested
on December 19.

## 6. Docker deployment

The application and database run as separate Compose services.

| Metric | Actual observation |
|---|---|
| Application base | python:3.12-slim |
| Database image | postgres:16-alpine |
| Application user | Non-root, UID 10001 |
| Application image disk usage | 347 MB |
| Image content size | 86.4 MB |
| Application RAM | 129.9 MiB / 256 MiB |
| PostgreSQL RAM | 37.54 MiB / 384 MiB |
| Combined container RAM | 167.44 MiB |
| Health | Both containers healthy |

These EC2 observations are resource snapshots, not load tests.

[Docker validation evidence](../evidence/aws/sync2-logs/ec2/docker-validation-20261219.txt).

[Docker validation evidence](../evidence/aws/sync2-logs/ec2/docker-validation-20261219.txt).

### Measured Docker optimizations

Existing local prototype benchmarks reported:

1. Slim image: 1680 MB to 233 MB, an 86.13% reduction.
2. Dependency-layer caching: mean source-only rebuild time
   decreased from 25.23 seconds to 0.96 seconds.

The integrated EC2 deployment validated the resulting
configuration. These local benchmark reductions must not
be interpreted as measured EC2 speedups.

See [Docker optimization results](../docker/optimizations.md).

## 7. Storage

### 7.1 Amazon S3

The private bucket uses:

- Block Public Access.
- Versioning.
- SSE-S3 encryption.
- TLS-only bucket policy.
- Noncurrent version expiration after 30 days.

Report photographs and logical database backups are
stored separately using the reports/ and backups/ prefixes.

Normal photo viewing is proxied through the application.
Authorized temporary access can use presigned URLs.

### 7.2 Amazon EBS

The 5 GiB encrypted data volume is formatted as ext4 and
mounted at /mnt/data.

PostgreSQL stores persistent files in /mnt/data/postgres.
The volume persisted through container failure and
EC2 stop/start.

Encrypted snapshots provide an additional recovery path.

## 8. Identity and access management

EC2 uses LabInstanceProfile with LabRole and IMDSv2
required, with a metadata response hop limit of two.

Temporary role credentials support S3 access without
static AWS access keys in the application environment.

An IAM CreateUser request was denied as expected in the
Learner Lab operator context.

The project documents a scoped least-privilege design,
but does not claim that custom IAM policies were deployed
where Learner Lab restrictions prevented them.

## 9. Networking and security

- TCP 80 permits public HTTP application access.
- TCP 22 is restricted to the administrator's IPv4 /32.
- TCP 5432 is not published on the host.
- TCP 5432 and 2222 were unreachable from an external test.
- PostgreSQL communicates with FastAPI on the Docker network.

[Network boundary evidence](../evidence/aws/sync2-logs/local/network-boundary-20261219.txt).

[Network boundary evidence](../evidence/aws/sync2-logs/local/network-boundary-20261219.txt).

Independent non-admin SSH source verification remains
an open evidence item under issue #6.

The core HTTP connection is not encrypted. Synthetic data
should be used. HTTPS is outside the core deployment scope.

## 10. Automation

Operational scripts support:

- EC2 startup and application health verification.
- Encrypted EBS snapshots.
- PostgreSQL logical backups to S3.
- Transactional database restoration from S3.
- Project resource teardown.

All recovery scripts used in the core tests were executed
against the live deployment. Destructive final teardown
is intentionally deferred until after the demonstrations
and bonus work.

## 11. Verification results

| Test | Outcome |
|---|---|
| T1: Health and report creation | PASS |
| T2: Upload validation and boundary size | PASS |
| T3: Search, filters and authorization | PASS |
| T4: S3 versioning and claiming | PASS |
| T5: S3 security and photo proxy | PASS |
| T6: Network and IAM boundaries | PASS, see scope limitation in section 9 |
| T7: Container failure and recovery | PASS |
| T8-A: EBS snapshot recovery | PASS |
| T8-B: S3 logical database recovery | PASS |

The recorded result table contains 28 successful listed checks.

After the UI update, T1-T4 and the T5 photo-proxy checks
were rerun: 40/40 automated checks passed.

[Regression evidence](../evidence/aws/sync2-logs/regression-results.md).

[Regression evidence](../evidence/aws/sync2-logs/regression-results.md).

Real browser photo upload was also visually verified.

Detailed results: [Test result tables](../../tests/aws/test-result-tables.md).

## 12. Recovery testing

| Test | Observed result |
|---|---|
| Application container termination | Healthy again in 2 seconds |
| Database container termination | Recovery verified after 15 seconds |
| EBS snapshot recovery | Seven reports recovered; marker verified; 94 seconds |
| S3 database recovery | 15 of 15 reports recovered; 6 seconds |

T7 verified automatic restarts and persistent database data.

T8-A restored an encrypted snapshot to a separate EBS
volume. The restored filesystem was inspected read-only;
PostgreSQL recovery was tested on a temporary copy.
The original volume was preserved.

T8-B generated a logical SQL dump, uploaded it to S3,
preserved the original database directory, initialized
an empty database and restored the dump transactionally.
All 15 reports and three marker reports were verified.

The measured recovery durations are test-specific observations,
not production recovery-time guarantees.

## 13. Cost analysis

Project planning estimates:

| Scenario | Estimate |
|---|---:|
| 50 active hours | $2.58 |
| 100 active hours | $3.35 |
| Calculator baseline | $6.98 |

On 2026-12-19, Learner Lab displayed $0.10 used
out of a $50 budget, with approximately $49.90 remaining.

The displayed usage may be delayed and is not final billing.

No active NAT Gateways or allocated Elastic IPs were
observed. Historical billing charges were not independently
verified.

See [AWS credit tracker](../cost/credit-tracker.md).

## 14. Engineering trade-offs

| Decision | Selected approach |
|---|---|
| ADR-001 | EBS for database persistence; S3 for objects and backups |
| ADR-002 | Independent application and database containers |
| ADR-003 | Slim image and public subnet with restricted ingress |
| ADR-004 | FastAPI instead of Flask |

See [Architecture Decision Records](../architecture/decisions/).

## 15. Troubleshooting and lessons learned

### Learner Lab credentials expired

An EBS snapshot restore attempt failed with an explicit
IAM deny after the session expired. Restarting the lab
and refreshing the temporary credentials resolved it.
The subsequent restore passed.

### Dynamic EC2 public IPv4

The public address changed after EC2 stop/start.
The instance ID and persistent storage were retained.
The deployment configuration was updated with the new IP.

### Administrator public IP changed

SSH timed out when the administrator's network IP changed.
The SSH security group rule was updated to the new /32,
rather than allowing SSH from all internet addresses.

### Application deployment context

Docker operations initially failed when executed on the
local workstation instead of the EC2 host. The operator
verified the terminal context and reran the correct commands.

## 16. Limitations

- Single EC2 instance and Availability Zone; no host-level HA.
- Limited Learner Lab permissions and temporary sessions.
- No production-scale load testing.
- Recovery timings depend on workload and backup size.
- Core browser traffic uses HTTP.
- Independent non-admin probe verification is pending.
- Final secret/PII audit and teardown remain pending.
- Any non-synthetic contact details must be removed from
  demonstration records and evidence before submission.

## 17. Conclusion

The live AWS deployment demonstrated infrastructure
provisioning, isolated container networking, persistent
storage, IAM-based S3 access, application validation and
two distinct database recovery mechanisms.

The core test scripts passed, and the redesigned UI passed
the selected regression suite without observed failures.

The release remains subject to final evidence review
and completion or explicit documentation of open checks.

## 18. References

- [Shared configuration](../integration/shared-configuration.md)
- [Architecture and cited ADRs](../architecture/)
- [Docker benchmarks](../docker/optimizations.md)
- [Cost tracker](../cost/credit-tracker.md)
- [Redacted AWS execution logs](../evidence/aws/sync2-logs/)
- [AWS test results](../../tests/aws/test-result-tables.md)

## Review

**Reviewer:** Noreen — Pending final review.
