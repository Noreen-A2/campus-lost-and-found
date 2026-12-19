# Test Result Tables (T1–T8)

**Status:** every row is **NOT RUN**. Do not edit "Actual result" until a test has really been executed. Detailed steps: `t1-t6-test-cases.md`, `t7-t8-recovery-test-plan.md`.

| Test ID | Objective | Related requirement | Preconditions | Dependencies | Steps | Expected result | Actual result | Status | Evidence link | Related bug issue |
|---|---|---|---|---|---|---|---|---|---|---|
| T1.1 | Health 200 | `/health` | Stack up | #14 | see cases | 200 | — | NOT RUN | PENDING EVIDENCE | — |
| T1.3 | Create synthetic report | Submission | Synthetic data | #11, #14 | see cases | Created, ID+code | — | NOT RUN | PENDING EVIDENCE | — |
| T2.1 | Valid image accepted | Upload | Test image | #11, #8 | see cases | Accepted | — | NOT RUN | PENDING EVIDENCE | — |
| T2.2 | Spoofed file | Magic-byte | Fake .jpg | #11 | see cases | 400 | — | NOT RUN | PENDING EVIDENCE | — |
| T2.4 | Exactly 5 MB (5,242,880 B) accepted | 5 MB limit | Boundary file | #11 | see cases | Accepted | — | NOT RUN | PENDING EVIDENCE | — |
| T2.3 | Oversized | 5 MB | >5 MB file | #11 | see cases | 413 | — | NOT RUN | PENDING EVIDENCE | — |
| T3.1 | Keyword search | Search | Seed reports | #12 | see cases | Matches only | — | NOT RUN | PENDING EVIDENCE | — |
| T3.2 | Filters | Search | Seed reports | #12 | see cases | Filtered | — | NOT RUN | PENDING EVIDENCE | — |
| T3.3 | Invalid edit code | Auth | Report | #11 | see cases | 403 | — | NOT RUN | PENDING EVIDENCE | — |
| T4.1 | New S3 version, same key | Versioning | Bucket versioned | #8, #11 | see cases | +1 version | — | NOT RUN | PENDING EVIDENCE | — |
| T4.2 | Claim via edit code | Workflow | Open report | #11 | see cases | claimed | — | NOT RUN | PENDING EVIDENCE | — |
| T4.3 | Claim via coordinator code | Workflow | Code set | #11, #14 | see cases | claimed | — | NOT RUN | PENDING EVIDENCE | — |
| T5.1 | Block Public Access | S3 security | Bucket | #8 | see cases | All true | — | NOT RUN | PENDING EVIDENCE | — |
| T5.2 | Anonymous access denied | S3 security | Bucket | #8 | see cases | Denied | — | NOT RUN | PENDING EVIDENCE | — |
| T5.4 | Photo proxy | Proxy/no-store | Photo | #10 | see cases | Served via app | — | NOT RUN | PENDING EVIDENCE | — |
| T5.5 | LabRole access | Zero static keys | EC2 | #7, #14 | see cases | Works, no keys | — | NOT RUN | PENDING EVIDENCE | — |
| T5.6 | Presigned URL | Presign | Object | #8 | see cases | Works then expires | — | NOT RUN | PENDING EVIDENCE | — |
| T6.1 | 5432 unreachable | Network | EC2 IP | #6, #14 | see cases | Refused/timeout | — | NOT RUN | PENDING EVIDENCE | — |
| T6.3 | IAM create-user denied | IAM | LabRole | #7 | see cases | AccessDenied | — | NOT RUN | PENDING EVIDENCE | — |
| T1.2 | Health 503 while DB down | `/health` | Observed in T7 only | #14, #20 | observed in `t7_container_failure.sh` | 503 while db down | — | NOT RUN | PENDING EVIDENCE | — |
| T2.5 | 5,242,881 B rejected | 5 MB limit | Boundary file | #11 | see cases | 413 | — | NOT RUN | PENDING EVIDENCE | — |
| T4.4 | Wrong coordinator code | Auth | Open report | #11 | see cases | 403 | — | NOT RUN | PENDING EVIDENCE | — |
| T5.3 | Bucket hardening config | S3 security | Bucket | #8 | see cases | Matches plan | — | NOT RUN | PENDING EVIDENCE | — |
| T6.2 | Only 80 + admin /32 SSH open | SG design | SG exists | #6 | see cases | No other inbound rules | — | NOT RUN | PENDING EVIDENCE | — |
| T6.4 | No NAT / Elastic IP | Budget rule | Network built | #6 | see cases | Zero | — | NOT RUN | PENDING EVIDENCE | — |
| T7 | Container failure and restart | Resilience | Stack up | #14, #9 | `t7-t8-recovery-test-plan.md` §T7 | Both recover | — | NOT RUN | PENDING EVIDENCE | — |
| T8-A | Recovery via EBS snapshot | Recovery | Snapshot | #9, #14 | plan §T8-A | Data intact | — | NOT RUN | PENDING EVIDENCE | — |
| T8-B | Recovery via S3 dump | Recovery | Dump in S3 | #17, #14 | plan §T8-B | Data intact | — | NOT RUN | PENDING EVIDENCE | — |

T3.2 (filters) and T3.3 are one row each above; the scripts report each sub-check separately. Script per test: see `README.md` in this folder.

## Summary (fill in after execution)
Executed: 0 / 27 · Passed: — · Failed: — · Blocked: — · Reviewer: PENDING REVIEW
