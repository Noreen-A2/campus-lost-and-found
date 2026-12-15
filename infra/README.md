# infra/ — Network and compute

**Owner:** Jana (AWS Compute & Networking) · **Milestone:** M1

| Folder | Content |
|--------|---------|
| `network/` | VPC, public subnet (us-east-1a), Internet Gateway, route table, security group: CLI commands or scripts plus resulting configuration notes |
| `compute/` | EC2 launch configuration (Ubuntu 24.04, t3.micro, IMDSv2 hop limit 2, encrypted root, LabInstanceProfile), user-data script, boundary test plan and results |

All names and tags follow `docs/conventions/aws-naming.md`. Values such as CIDRs come from `docs/integration/shared-configuration.md`. Do not commit account IDs, resource IDs or IP addresses; redact them in evidence.
