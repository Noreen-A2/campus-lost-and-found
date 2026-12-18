# Docker test results

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | 16–17 December 2026

**Scope.** Windows Docker Desktop, Linux containers, temporary FastAPI application and PostgreSQL 16 Alpine. Results below summarize local terminal runs and saved evidence. No live cloud or final application result is claimed.

## Local evidence

| Check | Observed result | Evidence |
|---|---|---|
| Persistence | Row 1 remained after Compose down and up | [Before](evidence/before-recreation.png) · [After](evidence/after-recreation.png) |
| Application identity | UID 0 changed to UID 10001 | [Before](evidence/before-nonroot.png) · [After](evidence/after-nonroot.png) |
| Recovery | Shutdown followed by restart, counter 1 and HTTP 200. Initial counter cropped | [Logs](evidence/after-restart.png) |
| Image disk usage | 1.68 GB to 233 MB, about 86.13% lower | [Measurements](optimizations.md) |
| Rebuild duration | Mean 25.23 s to 0.96 s across three pairs, about 96.20% lower | [CSV](evidence/build-results.csv) |

## Remaining acceptance checks

- [ ] Repeat size, rebuild and RAM measurements with the final application and matched workloads.
- [ ] Confirm network boundaries on EC2.
- [ ] Verify EBS persistence after restart, backup restoration and S3 access with the operator.

MCP results are in `mcp-test-results.md` (MCP bonus, `feat/mcp-agent`) and the Azure Compose check is in `azure-deployment.md` (Azure bonus, `feat/azure-bonus`). See [deployment guide](deployment.md). AI assistance was used to organize the supplied results.
