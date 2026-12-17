# MCP Dependency Matrix

| Issue | Depends on | Blocks | Status |
|---|---|---|---|
| #24 Client access check | — (week 1) | #40 | PENDING REVIEW (partial observations) |
| #40 MCP README, remote tests, video | #24, #37, #36, #38 | #41 | BLOCKED |

| Dependency | Owner | Needed for |
|---|---|---|
| #35 Scoped `/api/v1` | Hana | Tool behaviour, 401/403 |
| #36 MCP server + 4 tools | Ali | All remote tests |
| #37 In-app agent | Maryam | R1, R2, Scene 1 |
| #38 MCP Docker + HTTPS | Ali | Public endpoint |
| #33 DuckDNS + 443 SG | Jana | Public URL |
| #32 Sync 3 deployment | Noreen | Live endpoint |
| #34 Security audit | Nour | A-tests review |

Open risk: Claude UI may not accept a static Bearer token (UNVERIFIED).

GitHub status (supplied 2026-12-17): #24 Backlog (no dependencies, can start now), #40 Backlog.
