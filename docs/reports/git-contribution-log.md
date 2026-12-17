# Git Contribution Log (Issue #42)

**Status:** IN PROGRESS. Issue #42 has no dependencies: start now and update as the project progresses. Initial Git history was retrieved on 2026-12-17 using read-only commands. Commit references are recorded below. PR numbers and final per-member attribution remain pending verification. Finalize using the Git history on `main`.

## Acceptance (issue #42)
All seven members listed; each member's commits and pull requests documented; nothing invented.

## Method
Read-only commands: `git shortlog -sne --all`, `git log --all --format="%h | %an | %ad | %s" --date=short`, `git log --author=<id> --oneline`, `git log --merges --oneline`, plus the PR list from GitHub.

Branch strategy: merge commits keep each member's commits visible (plan §3.1).

Initial Git history inspected: 2026-12-17.

Record the commit the final log was generated at: PENDING.

Current commit references include all available branches, not only commits merged into `main`.

## Roster and planned areas (from plan v2)

| Member | Student ID | GitHub identity | Assigned area | Related issues | Commit count | Commit refs | PR refs | Contribution summary | Evidence | Review |
|---|---|---|---|---|---|---|---|---|---|---|
| Noreen Osama Youssry Abdelwahab | 23102386 | Noreen-A2 (two email identities) | Architecture, AWS ops, governance | #1–3, 22, 23, 25, 32, 43 | 6 observed | PENDING | PENDING | PENDING | PENDING EVIDENCE | PENDING REVIEW |
| Jana Mohamed Elghanam | 23101867 | jana / jana111444 | Compute & networking | #4–6, 26, 33, 44 | 38 observed | 207f4c6, 153be81, 207d961, 3883ef8, 7f0b5ce, 2f209bf, 0f34190, a6f208c, 9d7ba0c, 1d3879e, 7da7629 | PENDING | Network and Azure planning documentation; full history pending verification | Git history | PENDING REVIEW |
| Nour Ahmed Rashad | 23101495 | nourrashadd | Identity & storage | #7–9, 27, 34, 41, 44 | 30 observed | PENDING | PENDING | PENDING | PENDING EVIDENCE | PENDING REVIEW |
| Hana Sherif Abdelmoniem Mohamed Elanshassy | 23101499 | HanaElanshassy | Application development | #10–12, 28, 35 | 4 observed | 154d907 | PENDING | AzureBlobStorage adapter with SAS URL generation and tests; remaining contributions pending verification | Git history | PENDING REVIEW |
| Ali Hassan Hezema | 23101422 | PENDING VERIFICATION | Docker, MCP server | #13–15, 29, 36, 38 | PENDING VERIFICATION | PENDING | PENDING | PENDING | PENDING EVIDENCE | PENDING REVIEW |
| Maryam Mohamed Sameh | 23101479 | Maryam Mohamed Sameh Salah | Automation, cost, AI agent | #16–18, 30, 37, 39 | 4 observed | 953da6d, 3d43c4a, 3d148eb | PENDING | MCP dependency updates, HTTP error handling and branch integration; remaining contributions pending verification | Git history | PENDING REVIEW |
| Jowairya Mohamed Fahmy Mohamed Kassem | 23101379 | jowairyakassem | Testing & documentation | #19–21, 24, 31, 40, 42 | 4 observed | b2392b0, e7ba708, 1ab7003, a54c53d | PENDING | T1–T6 verification documentation, T7–T8 recovery plans, core report and README drafts, MCP access documentation | Git history | PENDING REVIEW |

**Note:** Commit counts are preliminary results from `git shortlog -sne --all`. They represent Git author identities across available branches, not finalized contributions merged into `main`.

## Recorded Git commits (2026-12-17)

Source command:

`git log --all --format="%h | %an | %ad | %s" --date=short`

| Commit | Author | Date | Commit message |
|---|---|---|---|
| b2392b0 | jowairyakassem | 2026-12-17 | docs(docs): add MCP client access checklist and note |
| e7ba708 | jowairyakassem | 2026-12-17 | docs(docs): add core report and README drafts |
| 1ab7003 | jowairyakassem | 2026-12-17 | docs(tests): add T7-T8 recovery test plan |
| a54c53d | jowairyakassem | 2026-12-17 | docs(tests): add T1-T6 verification plan and test cases |
| 154d907 | HanaElanshassy | 2026-12-17 | feat(storage): implement AzureBlobStorage adapter with SAS URL generation and tests (#28) |
| 39bf816 | Claude | 2026-12-17 | fix(storage): address PR 48 review (restored copy, T8, bucket tags, re-runs, test objects) |
| cd92e76 | Claude | 2026-12-16 | docs(security): interim MCP security audit and final-audit procedure (#34, #41) |
| a565df9 | Claude | 2026-12-16 | docs(iam,reports): Azure RBAC notes and storage/IAM-vs-RBAC report draft (#27, #44) |
| c0a365f | Claude | 2026-12-16 | feat(azure-storage): Managed Disk, snapshot recovery, private Blob + SAS, container-scoped RBAC (#27) |
| 07d6142 | Claude | 2026-12-16 | feat(iam): prove zero-static-key S3 access and make the TLS-only test meaningful |
| 11f36a3 | Claude | 2026-12-16 | fix(storage): put shebang on line 1 and make storage scripts shellcheck-clean |
| 953da6d | Maryam Mohamed Sameh Salah | 2026-12-17 | fix: preserve HTTP errors from MCP sessions |
| 3d43c4a | Maryam Mohamed Sameh Salah | 2026-12-17 | fix: add MCP and OpenAI dependencies |
| 207f4c6 | jana | 2026-12-17 | Clarify Azure deployment runbook and acceptance evidence |
| 153be81 | jana | 2026-12-17 | Document Azure VM choices and AWS mapping for issue 26 |
| 207d961 | jana | 2026-12-17 | Check available burstable Azure VM SKUs |
| 3d148eb | Maryam Mohamed Sameh Salah | 2026-12-17 | Merge remote-tracking branch 'origin/feat/application' into feat/mcp-agent |
| 3883ef8 | jana | 2026-12-17 | Document Plan v2 network and compute deliverables |
| 7f0b5ce | jana | 2026-12-17 | Document Plan v2 network and compute deliverables |
| 2f209bf | jana | 2026-12-17 | Document Plan v2 network and compute deliverables |
| 0f34190 | jana | 2026-12-17 | Document Plan v2 network and compute deliverables |
| a6f208c | jana | 2026-12-17 | Add Plan v2 networking and Azure tags |
| 9d7ba0c | jana | 2026-12-17 | Add Plan v2 networking and Azure tags |
| 1d3879e | jana | 2026-12-17 | Add Plan v2 networking and Azure tags |
| 7da7629 | jana | 2026-12-17 | Add Plan v2 networking and Azure tags |

## Attribution notes

- `jana` and `jana111444` share the same Git email address. Their combined observed count is 38.
- `Noreen-A2` appears under two email identities. Their combined observed count is 6.
- `Claude` has 8 observed commits in `git shortlog`, but only 6 are included in the supplied commit list.
- Claude-authored commits must not be attributed to individual members without confirmation from PR ownership, GitHub history or the team.
- Ali's Git author identity remains unverified.
- The recorded commits are a partial extract, not the complete project contribution history.
- PR references and final contribution totals remain pending verification.

## Checks to perform

- [ ] All 7 members appear in `shortlog`; aliases/email variants merged via `.mailmap` only if the owner approves.
- [ ] Confirm Ali's Git identity and contributions.
- [ ] Verify attribution of Claude-authored commits.
- [ ] Retrieve the remaining commit references for each member.
- [ ] Verify PR numbers, authors and merge status using GitHub.
- [ ] Commits follow Conventional Commits; no commit contains secrets.
- [ ] Every PR was merged with a merge commit.
- [ ] Contribution summaries are written from actual diffs, not from this plan.
- [ ] Regenerate the final contribution log from the completed `main` history.
- [ ] Obtain team lead review.

## Sign-off

Prepared by: Jowairya (IN PROGRESS) · Reviewed by: Noreen (PENDING REVIEW)