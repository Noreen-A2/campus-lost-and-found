# Deployment strategy and cloud execution model

**Owner:** Noreen (Single AWS Account Operator) with Jana (Azure Operator, recommended).

## 1. Execution model: GitHub-first, single-account execution

All AWS work runs in **one AWS Academy Learner Lab account owned by Noreen**. She is the only person who runs live AWS steps.

```
 Teammate (local)                     GitHub                         Noreen (AWS Learner Lab)
 ───────────────                      ──────                         ────────────────────────
 write script/code  ──push branch──▶  PR → review → merge  ──pull──▶ run in lab, capture output
 bash -n, shellcheck,                                                     │
 pytest, docker build                 docs/evidence/aws/  ◀──commit── redacted logs & screenshots
                                      issue comment with result ◀──────┘
```

- Teammates never need AWS credentials. They verify syntax and unit tests locally and push clean PRs, which keeps individual Git contribution logs.
- Noreen runs each script exactly as committed. If something fails, she posts the redacted error on the issue and the author fixes it on their branch.
- **Azure:** one teammate with Azure for Students (recommended: Jana) is the **single Azure Operator** inside one Resource Group (`rg-clf-bonus`). Evidence goes to `docs/evidence/azure/`.
- **Remote testing:** Jowairya runs public browser tests, Claude connector tests, Codex CLI tests and 401/403 checks from her own laptop against the live URLs.

Credentials rule: Learner Lab credentials, Azure keys, DuckDNS token, LLM keys and Bearer tokens are never shared in chat or committed. Teammates who need to test a live URL receive only the URL and, for MCP tests, a dedicated token over a private channel.

## 2. Learner Lab constraints and mitigations

| Constraint | Mitigation |
|-----------|------------|
| 4-hour session; EC2 stops; public IP changes | `ec2-restart-and-status.sh` restarts, prints new IP, checks `/health`, refreshes DuckDNS |
| No custom IAM roles/policies | `LabInstanceProfile`/`LabRole`; least-privilege policy documented in `docs/iam/` only |
| Snapshot restore may be blocked | Record exact error; instructor-approved alternative |
| Credits | Weekly credit report (Maryam's tracker, Noreen supplies balances) |

## 3. Phases and sync gates

### Phase 1: Core AWS MVP (~50% of schedule)

| Step | Who runs | Scripts / artefacts | Evidence |
|------|----------|---------------------|----------|
| Parallel GitHub sprint | All | App + pytest, network/storage/ops scripts, Docker files, tests, diagram, trade-offs | PRs |
| **AWS Sync 1** | Noreen | `scripts/aws/network/*` (VPC, subnets, IGW, routes, SG, EC2, optional S3 endpoint), `scripts/aws/storage/*` (LabRole, denied IAM, EBS, S3) | `docs/evidence/aws/sync1-*` |
| **AWS Sync 2** | Noreen | Deploy app with `compose.yaml` (EC2-only `.env`, no AWS keys), `/health`, `docker stats` < 1 GiB; Maryam's restart, snapshot, pg_dump/restore; Jowairya's T1–T8 and recovery tests | `docs/evidence/aws/sync2-*` |
| **Exit Gate 1** | Noreen | All T1–T8 + dual DB recovery verified → tag `v1.0-core-aws` | |

### Phase 2: Azure bonus (~20%)

| Step | Who runs | Content |
|------|----------|---------|
| Parallel GitHub sprint | Hana, Jana, Nour, Ali, Maryam | `AzureBlobStorage` + SAS; VNet/VM, Managed Disk/Blob/RBAC, Docker guide, `az` scripts |
| **Azure Sync** | Azure Operator | VNet/NSG/VM, Managed Disk + snapshot recovery, Blob/SAS, least-privilege RBAC, Docker Compose, 3+ `az` commands |
| Report | Jana + Nour draft, Noreen final edit | 4–6 page AWS–Azure report from hands-on notes |
| **Exit Gate 2** | Noreen | Report + 5–8 min video; `az group delete` right after filming → tag `v1.1-azure-bonus` |

### Phase 3: AI Agent & MCP bonus (~25%)

| Step | Who runs | Content |
|------|----------|---------|
| Parallel GitHub sprint | Hana, Ali, Maryam, Jana, Nour | Hana `/api/v1`; Ali `mcp_server/` + `compose.mcp.yaml` + Caddy; Maryam `/assistant` agent + DuckDNS refresh; Jana DuckDNS + 443 SG script; Nour security audit |
| **AWS Sync 3** | Noreen + Jowairya (remote) | SG → 443 + admin SSH; `docker compose -f compose.yaml -f compose.mcp.yaml up -d`; remote tests for agent, Claude, Codex, 401/403; MCP video |
| **Exit Gate 3** | Noreen | MCP diagram, README, 4-scene video with tokens hidden → tag `v1.2-mcp-bonus` |

### Phase 4: Final audit and teardown (~5%)

- Jowairya compiles the 7-member Git contribution log.
- Nour and Noreen verify zero committed secrets, zero PII, and that standalone `docker compose up` still works.
- Noreen runs `aws-teardown.sh`; the Azure Operator confirms zero active Resource Groups.

## 4. Restart routine after a lab reset

1. Start the Learner Lab session.
2. `scripts/aws/ops/ec2-restart-and-status.sh` → starts EC2, prints the new public IP, updates DuckDNS (Phase 3), checks `/health`.
3. Update `ADMIN_CIDR` in `infra.env` and the SG if your own IP changed.

## 5. Teardown checklist

AWS (`scripts/aws/ops/aws-teardown.sh`):

- [ ] Final `pg_dump` kept where the team needs it (outside AWS)
- [ ] EC2 terminated
- [ ] Unattached EBS volumes deleted
- [ ] EBS snapshots deleted
- [ ] All S3 object versions and delete markers removed, bucket deleted
- [ ] VPC endpoint, SG, route tables, IGW, subnets, VPC deleted
- [ ] Tag search returns no `Project=campus-lost-and-found` resources
- [ ] DuckDNS record pointed away or removed

Azure (`scripts/azure/ops/azure-teardown.sh`):

- [ ] `az group delete --name rg-clf-bonus`
- [ ] `az group list` shows no project Resource Group
