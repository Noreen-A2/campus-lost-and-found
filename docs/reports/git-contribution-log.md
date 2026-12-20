# Git Contribution Log (Issue #42)

**Status:** GENERATED from the real history of `main` (head `d560bd1`) on 2026-12-20 04:14 UTC. Review by Noreen: PENDING REVIEW.

Source: read-only GitHub API (`gh api repos/<repo>/commits`, `gh pr list --state merged`). Generator: `scripts/docs/generate-contribution-log.ps1`. Only GitHub usernames appear here: no real names, emails or student IDs (final audit #41).

## Per member
| Area / role | GitHub username | Related issues | Commits on main (own, +merge commits) | First..last commit (conventional ratio) | Merged PRs authored | Contribution (from PR titles) |
|---|---|---|---|---|---|---|
| Solution architect & AWS operator | Noreen-A2 | #1-3, 22, 23, 25, 32, 43 | 15 (+17 merge) | b3d70ec..d560bd1 (2026-12-15 to 2026-12-20) (15/15 conventional) | #53, #57, #59, #60, #61, #62 | chore(repo): make Noreen the only code owner so main needs her approval; feat(ui): redesign frontend with navy/teal portal theme; fix(ops): skip EBS volumes already deleting during teardown; fix(ops): restore with -f - and harden teardown safety checks |
| Compute & networking | jana111444 | #4-6, 26, 33, 44 | 52 (+0 merge) | d2f8878..e5d094a (2026-12-17 to 2026-12-18) (32/52 conventional) | #47 | Add AWS core networking and compute deliverables |
| Identity & storage | nourrashadd | #7-9, 27, 34, 41, 44 | 30 (+1 merge) | 3983866..4c0374d (2026-12-16 to 2026-12-17) (0/30 conventional) | #52, #55 | feat(storage-iam): core EBS, S3 and LabRole storage work (#7, #8, #9, #41); feat(docker): Ali's core Dockerfile, Compose and optimizations |
| Application development | HanaElanshassy | #10-12, 28, 35 | 5 (+0 merge) | 4932744..5bc3cd9 (2026-12-16 to 2026-12-17) (5/5 conventional) | #49 | feat(app): implement core FastAPI application, validation, UI, and tests (#10, #11, #12) |
| Docker, deployment & MCP server | alihassan78e | #13-15, 29, 36, 38 | 2 (+0 merge) | e9a69b4..cc54c74 (2026-12-18 to 2026-12-18) (2/2 conventional) | none | no merged PRs authored |
| Automation, cost & AI agent | maryamsamehhh | #16-18, 30, 37, 39 | 20 (+1 merge) | d5c83cd..ae94769 (2026-12-17 to 2026-12-19) (16/20 conventional) | #46, #54, #58 | feat(agent): add in-app /assistant with MCP tool discovery; Add AWS EC2 and EBS Snapshot Automation Scripts; Feat/issue 17 ops from main |
| Testing & documentation | jowairyakassem | #19-21, 24, 31, 40, 42 | 11 (+2 merge) | a54c53d..c6058c4 (2026-12-17 to 2026-12-19) (11/11 conventional) | #50, #56 | docs: pre-implementation test plans, report drafts, MCP access note (Refs #19 #20 #21 #24 #42); test(tests): add T1-T8 verification scripts and result tables |

## Totals
- Commits on `main`: 174 (21 merge commits). Merged PRs into `main`: 15.
- Members with at least one mapped commit: 7 of 7.
- Commits not attributed to a mapped member (bots, unlinked email, other usernames): 18.

## How this was produced
1. `.\scripts\docs\generate-contribution-log.ps1 -ListAuthors`, then rerun with `-Map login=role-code,...`.
2. Merge commits keep each member's own commits visible (plan 3.1). "Conventional" counts subjects such as `feat(app): ...`; merge commits are excluded from that ratio.
3. The contribution column quotes the first four PR titles only. For a fuller summary read the diffs: `git log --author=<name> --stat`.
4. Secrets and PII scan is a separate task (#41); this file records none.

## Sign-off
Reviewed by: PENDING REVIEW
