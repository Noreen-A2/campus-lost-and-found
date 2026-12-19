# MCP Live Validation

Operator: Noreen
Date: 2026-12-19/20
Tested commit: b1ad283
Endpoint: https://clf-aiu.duckdns.org/mcp

| Test | Result |
|---|---|
| HTTPS and application health | PASS |
| Authentication and authorization | 8/8 PASS |
| Local regression tests | 54/54 PASS |
| Full test suite reported by Claude | 68/68 PASS |
| Web assistant | PASS |
| Guest mode | PASS, 3.3 seconds |
| Claude search and details | PASS, report 91 |
| Claude readonly write | 403 denied |
| Claude student write | PASS, report 95 |
| Codex search and details | PASS, report 95 |
| Cross-client integration | PASS |

Last reachability recheck returned HTTP 000.
Repeat after restarting Learner Lab.

ChatGPT and Claude assisted with implementation,
debugging and review. Noreen performed live testing.
