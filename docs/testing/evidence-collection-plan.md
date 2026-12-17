# Evidence Collection Plan – Main AWS

**Status:** PENDING EVIDENCE. No evidence exists. Naming follows CONTRIBUTING.md §6 and docs/evidence/README.

## Locations
AWS `docs/evidence/aws/` (Noreen) · Azure `docs/evidence/azure/` (Azure Operator) · MCP `docs/evidence/mcp/` (Noreen and Jowairya). After a lab run Noreen commits evidence and comments the result on the issue.

## Naming (CONTRIBUTING.md §6)
`<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>`, e.g. `T4-s3-versions-before-20261220.txt`. Sync runs use `sync1-*`/`sync2-*` prefixes (deployment-strategy §3). Redact account IDs, public IPs, tokens, connection strings, SAS signatures.

## Redaction rules (mandatory)
Remove/mask: AWS account IDs (also in bucket names and ARNs), public IPs (use `<EC2_PUBLIC_IP>`), tokens, passwords, edit codes, `COORDINATOR_CODE`, presigned URL signatures, connection strings, real personal data. Review each file before commit; scan with the final secrets audit (#41).

## Evidence per test
| Test | Evidence | Collected by | Status |
|---|---|---|---|
| T1 | Status code log, detail page screenshot | Jowairya | PENDING EVIDENCE |
| T2 | 200/400/413 log | Jowairya | PENDING EVIDENCE |
| T3 | Search/filter screenshots, 403 log | Jowairya | PENDING EVIDENCE |
| T4 | S3 version lists before/after, claim screenshots | Noreen / Jowairya | PENDING EVIDENCE |
| T5 | BPA config, anonymous 403, proxy headers, presign log | Noreen / Jowairya | PENDING EVIDENCE |
| T6 | 5432 probe, SG list, AccessDenied | Jowairya / Noreen | PENDING EVIDENCE |
| T7 | Container status, timings, health log | Noreen | PENDING EVIDENCE |
| T8 | Snapshot/dump IDs (masked), counts, timings | Noreen | PENDING EVIDENCE |

Index of collected files: `docs/evidence/aws/INDEX.md` (to be created when evidence exists).
