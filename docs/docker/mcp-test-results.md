# MCP test results

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | 16–17 December 2026

**Scope.** Windows Docker Desktop, Linux containers, temporary FastAPI application, PostgreSQL 16 Alpine and an in-memory mock API. Results below summarize local terminal runs and saved evidence. The MCP server was later aligned with the application's /api/v1 (see the contract check below). No live cloud or final application result is claimed.

## Local evidence

| Check | Observed result | Evidence |
|---|---|---|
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

### Contract check against the application API

After integration, the four tools were called through the MCP server against the application's /api/v1 (feat/mcp-agent) running locally with MCP_ENABLED=true: reads returned 200, a student create returned 201, readonly writes and cross-user claims returned 403, a missing report returned 404, and missing or invalid tokens returned 401. Logs showed tool, caller role and status without tokens. This was not run in Docker.

## Remaining acceptance checks

- [ ] Record explicit rejection of an invalid nonempty token and a valid tool call through trusted HTTPS.
- [ ] Verify authorization and contact redaction on the integrated API. Repeat ownership tests and confirm rejected writes leave data unchanged.
- [ ] Confirm DuckDNS, public certificate trust, real client integration and network boundaries on EC2.

See [MCP guide](mcp-guide.md) and [HTTPS deployment](mcp-deployment.md). AI assistance was used to organize the supplied results.
