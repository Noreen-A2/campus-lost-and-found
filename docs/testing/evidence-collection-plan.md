# Evidence Collection Plan – Main AWS

**Status:** COLLECTED for T1–T8 (2026-12-19). Index: `docs/evidence/aws/INDEX.md`. Redaction review by Noreen pending. Naming follows CONTRIBUTING.md §6 and docs/evidence/README.

## Locations
AWS `docs/evidence/aws/` (Noreen) · Azure `docs/evidence/azure/` (Azure Operator) · MCP `docs/evidence/mcp/` (Noreen and Jowairya). After a lab run Noreen commits evidence and comments the result on the issue.

## Naming (CONTRIBUTING.md §6)
`<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>`, e.g. `T4-s3-versions-before-20261220.txt`. Sync runs use `sync1-*`/`sync2-*` prefixes (deployment-strategy §3). Redact account IDs, public IPs, tokens, connection strings, SAS signatures.

## Redaction rules (mandatory)
Remove/mask: AWS account IDs (also in bucket names and ARNs), public IPs (use `<EC2_PUBLIC_IP>`), tokens, passwords, edit codes, `COORDINATOR_CODE`, presigned URL signatures, connection strings, real personal data. Review each file before commit; scan with the final secrets audit (#41).

## Evidence per test
| Test | Evidence | Collected by | Status |
|---|---|---|---|
| T1 | Status code log, detail page screenshot | Jowairya | COLLECTED |
| T2 | 200/400/413 log | Jowairya | COLLECTED |
| T3 | Search/filter screenshots, 403 log | Jowairya | COLLECTED |
| T4 | S3 version lists before/after, claim screenshots | Noreen / Jowairya | COLLECTED |
| T5 | BPA config, anonymous 403, proxy headers, presign log | Noreen / Jowairya | COLLECTED |
| T6 | 5432 probe, SG list, AccessDenied | Jowairya / Noreen | COLLECTED |
| T7 | Container status, timings, health log | Noreen | COLLECTED |
| T8 | Snapshot/dump IDs (masked), counts, timings | Noreen | COLLECTED |

Index of collected files: `docs/evidence/aws/INDEX.md`. Note: evidence files keep the script log names (`<script>-<UTC timestamp>.txt`) instead of the `<test-id>-<name>-<date>` pattern; the index maps each to its tests.
