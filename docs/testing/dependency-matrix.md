# Dependency Matrix – Main AWS Project

**Status:** updated 2026-12-20. Test execution is recorded; closing each issue still needs Noreen's review.

| Issue | Title | Depends on | Blocks | Status |
|---|---|---|---|---|
| #19 | T1–T8 verification scripts and result tables | #11, #12, #14, #6, #7, #8 | #21, #23 | EXECUTED 2026-12-19, review pending |
| #20 | T7–T8 container-failure and dual DB recovery | #14, #9, #17 | #21, #23 | EXECUTED 2026-12-19, review pending |
| #21 | Master README and core technical report | #19, #20, #15, #18, #2 | #41 | README results section and core report written, final review pending |
| #42 | Git contribution log | Final Git history (M7) | — | Generated from `main` by `scripts/docs/generate-contribution-log.ps1`; Noreen's sign-off pending |

## Detail
| Dependency | Owner | Needed for |
|---|---|---|
| #11 submit/update, validation, edit codes | Hana | T1–T4 |
| #12 search, grid, detail | Hana | T3 |
| #14 Compose + EC2 deployment | Ali / Noreen | T1–T8 |
| #6 network boundary tests | Jana | T6 |
| #7 IAM matrix, denied-IAM | Nour | T5.5, T6.3 |
| #8 S3 bucket, presigned, versioning | Nour | T4.1, T5 |
| #9 EBS, snapshot, restore | Nour | T7, T8-A |
| #17 DB backup/restore scripts | Maryam | T8-B |
| #15 Docker optimizations | Ali | Report §6 |
| #18 Pricing, credits | Maryam | Report §13 |
| #2 Trade-offs | Noreen | Report §14 |

Note: the main-AWS issue #42 and the `v1.0-core-aws` tag also rely on Noreen's review.

GitHub board status was last supplied on 2026-12-17 (#19, #20, #21 Todo; #42 Backlog) and has not been re-read; check the board before closing issues.
