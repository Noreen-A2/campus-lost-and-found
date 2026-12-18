# Docker and MCP test results

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | 16–17 December 2026

**Scope.** Windows Docker Desktop, Linux containers, temporary FastAPI application, PostgreSQL 16 Alpine and an in-memory mock API. Results below summarize local terminal runs and saved evidence. No live cloud or final application result is claimed.

## Local evidence

| Check | Observed result | Evidence |
|---|---|---|
| Persistence | Row 1 remained after Compose down and up | [Before](evidence/before-recreation.png) · [After](evidence/after-recreation.png) |
| Application identity | UID 0 changed to UID 10001 | [Before](evidence/before-nonroot.png) · [After](evidence/after-nonroot.png) |
| Recovery | Shutdown followed by restart, counter 1 and HTTP 200. Initial counter cropped | [Logs](evidence/after-restart.png) |
| Image disk usage | 1.68 GB to 233 MB, about 86.13% lower | [Measurements](optimizations.md) |
| Rebuild duration | Mean 25.23 s to 0.96 s across three pairs, about 96.20% lower | [CSV](evidence/build-results.csv) |
| Azure Compose | Local syntax validation returned 0 | [Screenshot](evidence/azure-compose-validation.png) |
| MCP access | Missing token returned 401. Valid initialization returned protocol 2025-03-26 | [Missing](evidence/mcp-auth-unauthorized.png) · [Valid](evidence/mcp-valid-token.png) |
| Tool discovery | Four tools registered | [Tools](evidence/mcp-four-tools.png) |
| Production configuration | Only Caddy publishes 443, EBS path configured, Caddy validation passed | [Offline output](evidence/production-validation-20261217-014628.txt) |

## Additional observations from the supplied terminal transcript

| Test | Observed result |
|---|---|
| Search and details | wallet returned Black Wallet. Report 2 returned Blue Backpack. |
| Student A | Created report 4 with status open (201), then claimed it (200). |
| Student B | Claiming Student A's report 1 returned upstream 403 and MCP isError=true. |
| Readonly | Creation returned upstream 403 and MCP isError=true. |
| Logging | Supplied MCP logs included tool, caller and status. No tokens were visible in that excerpt. |
| Local HTTPS | /health returned healthy, /db-test returned result 1 and /mcp returned 401 without credentials. The client skipped certificate verification. |

### Four-service snapshot

| Service | Memory (MiB) | Limit (MiB) | Status |
|---|---:|---:|---|
| App | 50.69 | 256 | Healthy |
| PostgreSQL | 27.94 | 384 | Healthy |
| MCP | 44.70 | 128 | TCP probe healthy |
| Caddy | 24.81 | 64 | Running |
| Total | 148.14 | 832 | Single local sample |

This sample cannot predict peak EC2 usage. The final four-service configuration was tested for unauthenticated HTTPS routing. Successful tool calls were observed before adding Caddy.

## Remaining acceptance checks

- [ ] Record explicit rejection of an invalid nonempty token and a valid tool call through trusted HTTPS.
- [ ] Verify authorization and contact redaction on the integrated API. Repeat ownership tests and confirm rejected writes leave data unchanged.
- [ ] Repeat size, rebuild and RAM measurements with the final application and matched workloads.
- [ ] Confirm DuckDNS, public certificate trust, real client integration and network boundaries on EC2.
- [ ] Verify EBS persistence after restart, backup restoration, S3 access and separate Azure Managed Disk and Blob tests with the operators.

See [MCP guide](mcp-guide.md), [HTTPS deployment](mcp-deployment.md) and [Azure guide](azure-deployment.md). AI assistance was used to organize the supplied results.
