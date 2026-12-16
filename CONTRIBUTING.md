# Contributing to Campus Lost and Found

This guide applies to all seven team members. If something is unclear, ask in the team chat or open an issue labelled `type:docs`.

## 1. Branches

Each member owns one **area branch**. Bonus work happens on two shared team branches.

| Branch | Owner | Purpose |
|--------|-------|---------|
| `main` | Noreen | Protected. Only reviewed PRs are merged. Release tags are cut here. |
| `infra/network` | Jana | AWS VPC, subnets, IGW, EC2, security groups, boundary tests, DuckDNS |
| `infra/storage-iam` | Nour | LabRole matrix, production policy, denied-IAM check, EBS & S3 scripts |
| `feat/application` | Hana | FastAPI backend, Jinja2 UI, PostgreSQL, storage layer, local tests |
| `feat/docker` | Ali | Dockerfile, `.dockerignore`, `compose.yaml`, optimization benchmarks |
| `infra/automation` | Maryam | AWS CLI ops scripts, S3 `pg_dump`/restore, teardown, cost tracking |
| `docs/testing` | Jowairya | T1–T8 scripts, master README, reports, Git contribution log |
| `feat/azure-bonus` | Team | Azure Blob + SAS adapter, Azure scripts, comparative report assets |
| `feat/mcp-agent` | Team | Scoped API (Hana), MCP server + Caddy + `compose.mcp.yaml` (Ali), `/assistant` agent (Maryam) |

Rules:

- Keep your area branch current: `git fetch origin && git merge origin/main` (or rebase if you have not shared the commits yet) before opening a PR.
- For a larger or experimental change you may cut a short-lived sub-branch from your area branch, e.g. `feat/application-search`, and merge it back into your area branch.
- On the shared bonus branches, each member commits **only in their own folders** to avoid conflicts; coordinate in the issue before touching someone else's files.
- **No bonus branch is merged into `main` before `v1.0-core-aws` is tagged.**

## 2. Release tags

| Tag | When | Gate |
|-----|------|------|
| `v1.0-core-aws` | End of Phase 1 | Core app, T1–T8 and dual DB recovery 100% verified |
| `v1.1-azure-bonus` | End of Phase 2 | AWS–Azure report, Azure demo video, `az group delete` done |
| `v1.2-mcp-bonus` | End of Phase 3 | MCP diagram, README, 4-scene demo video, tokens hidden |

Tags are annotated and created by Noreen on `main`: `git tag -a v1.0-core-aws -m "Core AWS project verified" && git push origin v1.0-core-aws`.

## 3. Commit conventions

[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/):

```
<type>(<scope>): <imperative summary, max 72 chars>

<optional body: what and why>

Refs #<issue>   or   Closes #<issue>
```

**Types:** `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`, `infra`

**Scopes:** `app`, `api`, `agent`, `mcp`, `db`, `storage`, `docker`, `caddy`, `network`, `compute`, `iam`, `ebs`, `s3`, `ops`, `azure`, `cost`, `tests`, `docs`, `security`, `evidence`, `repo`

Examples:

```
feat(app): add lost/found report submission form
fix(app): return 413 when upload exceeds MAX_UPLOAD_MB
infra(network): add private subnet 10.0.2.0/24 without IGW route
feat(mcp): add mark_report_claimed tool with typed schema
docs(evidence): add redacted AWS Sync 1 logs
```

Commit your own work from your own GitHub account. The individual Git contribution log is generated from these commits.

## 4. Script conventions (AWS and Azure)

Every script in `scripts/` must:

1. Start with `#!/usr/bin/env bash` and `set -euo pipefail`.
2. Load settings (region, admin IP /32, bucket name, instance ID, volume ID, DuckDNS domain, Azure names) from an untracked `infra.env` documented in [`infra.env.example`](infra.env.example). No hard-coded IDs, IPs or secrets.
3. Print clear progress logs (`[step] ...`, `[ok] ...`, `[error] ...`) so Noreen can capture output directly as evidence.
4. Be safe to re-run where possible; destructive scripts ask for confirmation.
5. Pass `shellcheck` and `bash -n` locally before you push (you cannot run them in the shared AWS lab yourself).
6. Include a header comment: purpose, required `infra.env` keys, example usage, expected output.

## 5. Pull requests

- Open a PR from your area branch to `main`. Use the PR template, link issues with `Closes #n`.
- Keep PRs focused (one or a few related issues); split large work.
- Describe **how you tested locally** and what Noreen must run in the lab, with the exact commands.
- **Review:** Noreen reviews every PR (CODEOWNERS); changes to another member's area also need that member's review.
- Noreen checks for secrets before merging (`.env`, `infra.env`, keys, tokens, connection strings, account IDs, IPs in screenshots).
- **Merge method: "Create a merge commit"** for area-branch PRs, so each member's individual commits stay in `main` history. Squash only for tiny fix-ups.
- After Noreen runs your work in the lab, she commits evidence to `docs/evidence/<cloud>/` and comments the result on your issue.

### Reviewer checklist

- [ ] Does what the issue asks, and nothing unrelated
- [ ] No secrets, tokens, account IDs, public IPs or real personal data
- [ ] Follows naming ([docs/conventions/naming.md](docs/conventions/naming.md)) and script conventions
- [ ] Respects [shared contracts](docs/integration/shared-configuration.md), or updates them in the same PR
- [ ] Core still starts with plain `docker compose up` and `MCP_ENABLED=false`
- [ ] Docs updated

## 6. Evidence

- Live-run logs and screenshots go in `docs/evidence/aws/`, `docs/evidence/azure/`, `docs/evidence/mcp/`.
- File names: `<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>`, e.g. `T6-db-port-blocked-20261220.txt`.
- Redact account IDs, public IPs, tokens, connection strings and SAS signatures before committing.

## 7. Definition of done

1. Acceptance criteria met; evidence attached to the PR, the issue or `docs/evidence/`.
2. PR reviewed and merged into `main`.
3. Related docs updated.
4. Temporary cloud resources removed or recorded in the cost tracker.
