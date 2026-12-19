# Test Result Tables (T1–T8)

**Status:** Executed on AWS; results recorded 2026-12-19. Review pending.

| Test ID | Objective | Related requirement | Preconditions | Dependencies | Steps | Expected result | Actual result | Status | Evidence link | Related bug issue |
|---|---|---|---|---|---|---|---|---|---|---|
| T1.1 | Health 200 | `/health` | Stack up | #14 | see cases | 200 | HTTP 200; database healthy | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t1_health_and_create-20261219T150233Z.txt) | — |
| T1.3 | Create synthetic report | Submission | Synthetic data | #11, #14 | see cases | Created, ID+code | HTTP 201; ID and edit code returned | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t1_health_and_create-20261219T150233Z.txt) | — |
| T2.1 | Valid image accepted | Upload | Test image | #11, #8 | see cases | Accepted | JPEG accepted; photo HTTP 200 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | — |
| T2.2 | Spoofed file | Magic-byte | Fake .jpg | #11 | see cases | 400 | HTTP 400 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | — |
| T2.4 | Exactly 5 MB (5,242,880 B) accepted | 5 MB limit | Boundary file | #11 | see cases | Accepted | 5242880 bytes accepted; HTTP 201 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | — |
| T2.3 | Oversized | 5 MB | >5 MB file | #11 | see cases | 413 | HTTP 413 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | — |
| T3.1 | Keyword search | Search | Seed reports | #12 | see cases | Matches only | Only matching report returned | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t3_search_and_auth-20261219T150234Z.txt) | — |
| T3.2 | Filters | Search | Seed reports | #12 | see cases | Filtered | Location, type and status filters passed | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t3_search_and_auth-20261219T150234Z.txt) | — |
| T3.3 | Invalid edit code | Auth | Report | #11 | see cases | 403 | HTTP 403; report unchanged | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t3_search_and_auth-20261219T150234Z.txt) | — |
| T4.1 | New S3 version, same key | Versioning | Bucket versioned | #8, #11 | see cases | +1 version | S3 versions increased from 1 to 2 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t4_versioning_claim-20261219T150320Z.txt) | — |
| T4.2 | Claim via edit code | Workflow | Open report | #11 | see cases | claimed | HTTP 200; status claimed | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t4_versioning_claim-20261219T150320Z.txt) | — |
| T4.3 | Claim via coordinator code | Workflow | Code set | #11, #14 | see cases | claimed | HTTP 200; status claimed | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t4_versioning_claim-20261219T150320Z.txt) | — |
| T5.1 | Block Public Access | S3 security | Bucket | #8 | see cases | All true | All four public access blocks enabled | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t5_s3_security-20261219T014303Z.txt) | — |
| T5.2 | Anonymous access denied | S3 security | Bucket | #8 | see cases | Denied | Anonymous access denied; HTTP 403 | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t5_s3_security-20261219T014303Z.txt) | — |
| T5.4 | Photo proxy | Proxy/no-store | Photo | #10 | see cases | Served via app | HTTP 200; no-store; correct content type | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t5_photo_proxy_check-20261219T150326Z.txt) | — |
| T5.5 | LabRole access | Zero static keys | EC2 | #7, #14 | see cases | Works, no keys | Upload through LabRole; no static AWS keys | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t5_photo_proxy_check-20261219T150326Z.txt) | — |
| T5.6 | Presigned URL | Presign | Object | #8 | see cases | Works then expires | URL worked before expiration; HTTP 403 afterward | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t5_s3_security-20261219T014303Z.txt) | — |
| T6.1 | 5432 unreachable | Network | EC2 IP | #6, #14 | see cases | Refused/timeout | Port 5432 unreachable | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t6_network_iam_boundary-20261219T020147Z.txt) | — |
| T6.3 | IAM create-user denied | IAM | Learner Lab operator role | #7 | see cases | AccessDenied | AccessDenied as expected | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t6_network_iam_boundary-20261219T020147Z.txt) | — |
| T1.2 | Health 503 while DB down | `/health` | Observed in T7 only | #14, #20 | observed in `t7_container_failure.sh` | 503 while db down | HTTP 503 observed while DB was unavailable | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t7_container_failure-20261219T031630Z.txt) | — |
| T2.5 | 5,242,881 B rejected | 5 MB limit | Boundary file | #11 | see cases | 413 | 5242881 bytes rejected; HTTP 413 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | — |
| T4.4 | Wrong coordinator code | Auth | Open report | #11 | see cases | 403 | HTTP 403 | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t4_versioning_claim-20261219T150320Z.txt) | — |
| T5.3 | Bucket hardening config | S3 security | Bucket | #8 | see cases | Matches plan | Versioning, encryption, TLS and lifecycle verified | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t5_s3_security-20261219T014303Z.txt) | — |
| T6.2 | Only 80 + admin /32 SSH open | SG design | SG exists | #6 | see cases | No other inbound rules | Only public 80 and admin /32 SSH 22 | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t6_network_iam_boundary-20261219T020147Z.txt) | — |
| T6.4 | No NAT / Elastic IP | Budget rule | Network built | #6 | see cases | Zero | Zero NAT Gateways and Elastic IPs | PASS | [Log](../../docs/evidence/aws/sync2-logs/local/t6_network_iam_boundary-20261219T020147Z.txt) | — |
| T7 | Container failure and restart | Resilience | Stack up | #14, #9 | `t7-t8-recovery-test-plan.md` §T7 | Both recover | App 2s; DB verified after 15s; data persisted | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t7_container_failure-20261219T031630Z.txt) | — |
| T8-A | Recovery via EBS snapshot | Recovery | Snapshot | #9, #14 | plan §T8-A | Data intact | 7 reports recovered; marker verified; 94s | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t8a_verify-20261219T024933Z.txt) | — |
| T8-B | Recovery via S3 dump | Recovery | Dump in S3 | #17, #14 | plan §T8-B | Data intact | 15/15 reports; 3 markers; health in 6s | PASS | [Log](../../docs/evidence/aws/sync2-logs/ec2/t8b_s3_recovery-20261219T035544Z.txt) | — |

T3.2 (filters) and T3.3 are one row each above; the scripts report each sub-check separately. Script per test: see `README.md` in this folder.

## Summary (fill in after execution)
Executed: 28 listed checks · Passed: 28 · Failed in final runs: 0 · Reviewer: PENDING REVIEW

## Verification notes

- Live execution was performed by Noreen.
- Regression testing after the UI update: 40/40 checks passed.
- Earlier unsuccessful attempts are retained as troubleshooting evidence.
- Independent non-admin SSH probe source verification remains pending under issue #6.
- T8-A restore initially encountered expired Learner Lab credentials; the subsequent run succeeded.
