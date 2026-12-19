# Verification Status: Verified vs Pending

**Baseline:** `main` at `d560bd1` (PR #46 merged), 20 December 2026.
**Rule:** a check is **Verified** only if there is a log, a test run or a recorded live result. Work the team reports as done but that is outside the repository is listed as **Reported complete** and is not counted as verified. Everything else is **Pending**, with the owner and the exact step to close it.

**Updated:** 20 December 2026 with the team's status. Release tags read from the remote: `v1.0-core-aws` → `103596e`, `v1.2-mcp-bonus` → `d560bd1`.

## 1. Verified on live AWS (Noreen, Learner Lab, 19 December 2026)

| ID | Check | Result | Evidence |
|---|---|---|---|
| T1.1, T1.3 | `/health` 200; synthetic report created with ID and edit code | PASS | `docs/evidence/aws/sync2-logs/ec2/t1_health_and_create-20261219T150233Z.txt` |
| T1.2 | `/health` 503 while the database is down | PASS (observed in T7) | `ec2/t7_container_failure-20261219T031630Z.txt` |
| T2.1 to T2.5 | Valid JPEG accepted; spoofed file 400; 5,242,880 B accepted; 5,242,881 B and larger 413 | PASS | `ec2/t2_upload_validation-20261219T150233Z.txt` |
| T3.1 to T3.3 | Keyword, location, type, status filters; wrong edit code 403, report unchanged | PASS | `ec2/t3_search_and_auth-20261219T150234Z.txt` |
| T4.1 to T4.4 | Same-key S3 versioning 1 → 2; claim by edit code and coordinator code; wrong coordinator code 403 | PASS | `ec2/t4_versioning_claim-20261219T150320Z.txt` |
| T5.1 to T5.3, T5.6 | Block Public Access; anonymous 403; versioning, SSE-S3, TLS-only, lifecycle; presigned URL valid then 403 | PASS | `local/t5_s3_security-20261219T014303Z.txt` |
| T5.4, T5.5 | Photo proxied with `no-store`; upload through LabRole with no static keys | PASS | `ec2/t5_photo_proxy_check-20261219T150326Z.txt` |
| T6.1 to T6.4 | 5432 unreachable; only 80 and admin /32 SSH; `iam create-user` denied; zero NAT Gateways and Elastic IPs | PASS | `local/t6_network_iam_boundary-20261219T020147Z.txt` |
| #6 | Independent non-admin probe (GitHub Codespaces): 80 open; 22, 5432, 2222 blocked | PASS | `local/network-boundary-20261219.txt` |
| T7 | App container restart in 2 s; database recovered in 15 s; data persisted on EBS | PASS | `ec2/t7_container_failure-20261219T031630Z.txt` |
| T8-A | EBS snapshot restored to a new volume; 7 reports and marker recovered in 94 s | PASS | `ec2/t8a_verify-20261219T024933Z.txt`, `local/t8a_*` |
| T8-B | S3 `pg_dump` restored transactionally; 15/15 reports and 3 markers; healthy in 6 s | PASS | `ec2/t8b_s3_recovery-20261219T035544Z.txt` |
| Regression | After the UI redesign: T1–T4 and T5 photo proxy, 40/40 checks | PASS | `docs/evidence/aws/sync2-logs/regression-results.md` |
| Docker on EC2 | Both containers healthy; app 129.9 MiB / 256 MiB; db 37.5 MiB / 384 MiB; app UID 10001 | Observed | `ec2/docker-validation-20261219.txt` |
| Cost | Learner Lab showed $0.10 used of $50 | Observed (delayed figure) | `docs/cost/credit-tracker.md` |

Total: 28 recorded checks, 28 passing in their final runs. Earlier failed attempts (expired lab credentials during T8-A, the first T7 variant) are kept as troubleshooting evidence.

## 2. Verified live for the MCP bonus (Noreen, 19 to 20 December 2026, commit `b1ad283`)

Source: `docs/evidence/mcp/live-validation-20261220.md`. Endpoint `https://clf-aiu.duckdns.org/mcp`.

| Check | Result |
|---|---|
| HTTPS certificate and `/health` through Caddy | PASS |
| Authentication and authorization tests | 8/8 PASS |
| Web assistant multi-step task | PASS |
| Guest read-only mode | PASS, 3.3 s |
| Claude custom connector: search and details | PASS (report 91) |
| Claude with the readonly token: write attempt | 403 as expected |
| Claude with a student token: create | PASS (report 95) |
| Codex CLI: search and details | PASS (report 95, created from Claude) |
| Cross-client consistency | PASS |

## 3. Verified in the repository (Claude, cloud sandbox, 19 December 2026, `d560bd1`)

These checks ran without AWS. They show that the code on `main` behaves as documented.

| Check | How | Result |
|---|---|---|
| Local test suite | `pytest -q` against PostgreSQL 16, `STORAGE_BACKEND=local`, Python 3.13 | **68 passed**, 0 failed |
| Standalone core from a fresh clone | `git clone`, `cp .env.example .env`, `docker compose up` | Both containers healthy; `/health` 200; app runs as UID 10001; only the app publishes a port (80); db exposes 5432 internally only; no `mcp` or `caddy` container; app 83 MiB, db 54 MiB at idle |
| Core independence | With MCP off: `GET /assistant`, `GET /api/v1/reports` | 404 and 404 |
| MCP authentication | `POST /mcp` with no token and with a wrong token | 401 and 401 |
| MCP tool discovery | MCP Python client `list_tools()` with a student token | 4 tools with typed input schemas (`keyword`; `report_id`; `title`, `description`, `campus_location`, `item_date`, `report_type`, optional `contact_note`; `report_id`) |
| MCP per-user scoping | readonly search and details; readonly `create_report`; student B `mark_report_claimed` on student A's report; student A claims own report | 200 (contact and owner hidden); 403; 403; 200 |
| MCP server-side validation | `item_date` in the future; `report_type="stolen"` | Rejected; rejected |
| MCP logging | Server log after all calls | `tool=… caller=<role> status=…` lines only; no token string present |
| Compose files | `docker compose config -q` for core, core + MCP, core + MCP + production | All valid |
| Secrets | gitleaks 8.21.2: full history of all branches (163 commits) and working tree | 0 findings |
| Shell syntax | `bash -n` on all 40 `.sh` files | 0 errors |
| Shell lint | `shellcheck -S warning` | 6 warnings, none blocking: 3 unused variables in `t3`/`t7` test scripts; 3 SC2337 (`docker compose config --services \| grep -q` under `pipefail`) in `db-backup-to-s3.sh` and `db-restore-from-s3.sh`, which can in rare cases report a missing service; the recorded runs were not affected |
| Personal data scan | `git grep` for emails, phone numbers, 12-digit account IDs, public IPs, student IDs | No real emails, phones, account IDs or public IPs. Synthetic test values only. Student IDs appear in `README.md` (team roster, expected) and in Ali's `docs/docker/*.md` headers |

The fresh-clone build needed a sandbox-only proxy certificate to reach PyPI; the repository's `Dockerfile` was not changed.

## 4. Reported complete (outside the repository, not re-checked here)

| Item | Reported by | Note |
|---|---|---|
| Four-scene MCP demo video (agent, Claude, Codex, 401) | Noreen, 20 December | Not in the repository. Tool-call visibility and hidden tokens still need the #41 sign-off |
| Evidence gallery (screenshots and HTML gallery) | Noreen, 20 December | Kept outside `docs/evidence/`, which this PR does not touch |
| Final presentation | Noreen, 20 December | Outline and demo checklist were prepared in the project files |

## 5. Pending

| Item | Why it is pending | Owner | How to close |
|---|---|---|---|
| Live MCP endpoint reachable at demo time | Last recheck returned no response because the lab had stopped | Noreen | Start the lab, run `ec2-restart-and-status.sh` with `DEPLOY_MODE=mcp`, then `curl -fsS https://clf-aiu.duckdns.org/health` |
| Final secret and PII sign-off on the video and gallery (#41) | The material is final but the sign-off is not recorded | Nour, Noreen | Check every frame and image for tokens, IPs, account IDs and real names; fill the sign-off table in `docs/security/final-audit.md` |
| Member AI-use statements | Only members can state their own use | All members | Fill section 4 of `docs/reports/ai-assistance-declaration.md` |
| Contribution log sign-off | Generated, not yet confirmed by members | Jowairya, Noreen | Each member checks their row |
| AWS teardown (#43) | Deliberately after grading and any live demo | Noreen | `scripts/aws/ops/aws-teardown.sh`, save its final verification output |
| Final credit reconciliation | Learner Lab figure is delayed | Noreen, Maryam | Record the final balance in `docs/cost/credit-tracker.md` after teardown |
| Live load or performance testing | Out of scope | — | Listed as a limitation in the report |

## 6. Not claimed

- The least-privilege IAM policy is documented but was not deployed (Learner Lab blocks custom policies).
- The Docker optimization percentages come from a local prototype, not from EC2.
- No S3 Gateway Endpoint was deployed.
- No high availability: one instance, one Availability Zone.
- Azure bonus: under consideration; nothing about it is claimed here.
