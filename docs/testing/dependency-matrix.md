# Dependency Matrix – Main AWS Project

**Status:** documentation of plan v2 dependencies; no issue is marked complete.

| Issue | Title | Depends on | Blocks | Status |
|---|---|---|---|---|
| #19 | T1–T8 verification scripts and result tables | #11, #12, #14, #6, #7, #8 | #21, #23 | BLOCKED (PENDING IMPLEMENTATION) |
| #20 | T7–T8 container-failure and dual DB recovery | #14, #9, #17 | #21, #23 | BLOCKED |
| #21 | Master README and core technical report | #19, #20, #15, #18, #2 | #41 | BLOCKED |
| #42 | Git contribution log | Final Git history (M7) | — | PENDING VERIFICATION |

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

GitHub status (supplied 2026-12-17): #19 Todo, #20 Todo, #21 Todo, #42 Backlog. #42 has no dependencies and may start now.
