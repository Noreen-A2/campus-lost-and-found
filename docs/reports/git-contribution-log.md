# Git Contribution Log (Issue #42)

**Generated from:** `main` at `d560bd1` (merge of PR #46), 20 December 2026, with read-only commands only.
**Method:** `git shortlog -sn --no-merges main`, `git log --author=<name> --numstat main`, merge commits on the first-parent history of `main`, and the GitHub pull-request list. Merge commits are counted separately from authored commits. Each member's Git identities were combined (for example `Noreen-A2` and `Noreen Osama`; `maryamsamehhh` and `Maryam Mohamed Sameh Salah`).

> Line counts measure text changed, not effort or quality. Moving a file counts its lines twice, documentation counts like code, and lines in commits written with an AI tool count for the person who committed them. Read the counts together with the summaries and the [AI-assistance declaration](ai-assistance-declaration.md).

## 1. Contribution table

| Member (GitHub) | Lead area | Authored commits on `main` | Lines + / − | Pull requests opened (merged) | Main contributions on `main` |
|---|---|---:|---:|---|---|
| Noreen (`Noreen-A2`) | Solution architect, integrator, single AWS operator | 15 (+17 merge commits as reviewer) | +6,229 / −1,545 | #45, #53, #57, #59, #60, #61, #62 | Repository setup, plan v2, CODEOWNERS and governance; core architecture diagram, workflow mapping and ADR-001 to ADR-004; every live AWS run (Sync 1 and 2) and the redacted evidence in `docs/evidence/aws/`; core technical report and README finalization; MCP deployment on EC2, Gemini provider support, latency and date fixes, model failover and guest mode (PR #46); MCP live validation with Claude and Codex; reviewed and merged all PRs |
| Jana (`jana111444`, commits as `jana`) | Compute & networking | 40 | +1,958 / −452 | #47 | VPC, subnet, IGW, route-table, security-group and EC2 launch scripts (IMDSv2, Docker install); `boundary-tests.sh` with independent non-admin probe and preflight checks; console fallback runbook; `update-sg-mcp-https.sh` (443 + admin SSH); moved bonus work off the core branch |
| Nour (`nourrashadd`) | Identity & storage | 30 (+1 merge commit) | +1,987 / −271 | #48, #52, #55 | LabRole permission matrix and least-privilege policy; `test-denied-iam.sh`, `check-instance-profile.sh`; S3 bucket creation, security, versioning and presigned-URL tests; encrypted EBS volume, mount, snapshot, restore and read-only mount scripts; EBS runbook; opened the PR that brought Ali's Docker work to `main` |
| Hana (`HanaElanshassy`) | Application development | 5 | +2,015 / −61 | #49 | FastAPI scaffold, models, storage layer (local and S3), `/health`; upload validation, edit codes, report service and routes; Jinja2 templates; pytest suite; scoped `/api/v1` with Bearer roles, 401/403 and readonly redaction (#35) |
| Ali (`alihassan78e`) | Docker & deployment, MCP server | 2 | +1,904 / −42 | (via #55 and #46) | Dockerfile, `.dockerignore`, `compose.yaml`, two measured optimizations and benchmark Dockerfiles; MCP server (`mcp_server/`), Caddy image and Caddyfiles, `compose.mcp.yaml`, `compose.production.yaml`, validation script |
| Maryam (`maryamsamehhh`) | Automation & cost, in-app agent | 20 (+1 merge commit) | +1,854 / −76 | #46, #54, #58 | `/assistant` agent with runtime MCP tool discovery (PR #46); `ec2-restart-and-status.sh`, `ebs-snapshot.sh`, `db-backup-to-s3.sh`, `db-restore-from-s3.sh`, guarded `aws-teardown.sh`; DuckDNS refresh; credit tracker |
| Jowairya (`jowairyakassem`) | Testing & documentation | 11 (+2 merge commits) | +1,528 / −181 | #50, #56 (#51 open) | T1 to T8 scripts and shared `lib.sh`; T1–T6 and T7–T8 plans, test cases and result tables; T7 fix so the restart policy is really exercised; README and report drafts; MCP README draft, client access checklist, remote test cases, four-scene video storyboard; evidence and defect templates |
| Claude Code (AI tool, not a member) | — | 18 | +3,465 / −2,627 | — | Listed for transparency. Details in the [AI-assistance declaration](ai-assistance-declaration.md) |

Authored-commit totals on `main`: 141 non-merge commits, 21 merge commits.

## 2. Merged pull requests

| PR | Opened by | Merged | Summary |
|---|---|---|---|
| #45 | Noreen-A2 | 2026-12-16 | Review fixes on the core scaffold |
| #49 | HanaElanshassy | 2026-12-17 | Core FastAPI application, validation, UI and tests (#10, #11, #12) |
| #47 | jana111444 | 2026-12-17 | AWS core networking and compute deliverables |
| #48 | nourrashadd | 2026-12-17 | Storage script fixes, interim security audit (bonus parts later moved off `main`) |
| #52 | nourrashadd | 2026-12-17 | Core EBS, S3 and LabRole storage work (#7, #8, #9) |
| #50 | jowairyakassem | 2026-12-17 | Test plans, report drafts, MCP access note |
| #53 | Noreen-A2 | 2026-12-17 | Noreen as the only code owner, so `main` needs her approval |
| #55 | nourrashadd | 2026-12-18 | Ali's Dockerfile, Compose and optimizations |
| #54 | maryamsamehhh | 2026-12-18 | EC2 restart and EBS snapshot automation |
| #56 | jowairyakassem | 2026-12-19 | T1 to T8 verification scripts and result tables |
| #57 | Noreen-A2 | 2026-12-19 | Frontend redesign |
| #58 | maryamsamehhh | 2026-12-19 | S3 database backup, restore and teardown (#17) |
| #59, #60 | Noreen-A2 | 2026-12-19 | Teardown and restore fixes found during live runs |
| #61, #62 | Noreen-A2 | 2026-12-19 | Core documentation, evidence and network boundary closure |
| #46 | maryamsamehhh | 2026-12-20 | AI Agent & MCP bonus: `/assistant`, MCP server and overlays, `/api/v1`, provider failover and guest mode |

Open: #51 (Azure evidence checklist, Jowairya). It belongs to the Azure bonus, which is not part of the team submission.

## 3. Notes for graders

- All live AWS work ran in Noreen's single Learner Lab account by design (plan v2, section 1.1), so teammates' scripts were executed and evidenced by Noreen. The author of each script is the person who wrote it; the evidence logs show Noreen as the operator.
- Ali's two commits contain all of his Docker and MCP work as two large commits, which is why his commit count is low compared with his line count.
- Jana's count includes ten small commits that moved bonus deliverables off the core branch.
- Five of Noreen's setup commits and both of Ali's commits carry a `Co-Authored-By: Claude` trailer; see the declaration.

## 4. Reproduce

```bash
git fetch origin main && git checkout d560bd1
git shortlog -sn --no-merges HEAD
git log --merges --first-parent --format='%h %an %s' HEAD
git log --no-merges --author='<name>' --numstat --format= HEAD | awk '{a+=$1; d+=$2} END {print "+"a, "-"d}'
```

## Sign-off

Generated by Claude from read-only Git and GitHub data. To be checked by Jowairya (owner of #42) and approved by Noreen. Each member should confirm their row.
