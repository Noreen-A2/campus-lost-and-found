# Four-Scene MCP Demo Storyboard (Issue #40)

**Status:** PENDING DEPLOYMENT. No video exists. Total ≈ 5–6 min (estimate). **Tokens must never be visible:** use env vars, mask/blur, pause recording when entering secrets, review each frame before publishing. Synthetic data only.

| Scene | Objective | Environment | Setup | Steps | Expected visible outcome | Evidence | Security | ≈ Time |
|---|---|---|---|---|---|---|---|---|
| 1 In-app `/assistant` | Show multi-step tool use | Live HTTPS app, `MCP_ENABLED=true` | Valid token/LLM key set server-side; seeded synthetic reports | Open `/assistant`; request search → details → claim; expand Tool Call Trace | Ordered tool calls, final answer | R1, R2 recording | Key not on screen | 90 s |
| 2 Claude connector | Show MCP in Claude | Claude Free account, connector added to `https://<domain>/mcp` | Connector added before recording (**auth method UNVERIFIED**) | List tools; run a read, then a write | Tool calls and results | R3–R5 | Hide token fields | 90 s |
| 3 Codex | Show CLI use | Terminal with `CLF_MCP_TOKEN` already exported | Config.toml uses env var name only | `codex mcp list`; ask Codex to search and fetch a report | Server + tools, results | R6–R7 | Don't `echo` token; crop username path | 80 s |
| 4 Auth | Show 401 and 403 | Terminal or client | Tokens for two users prepared | Call without token → 401; use student_b on student_a's report → 403 | Status codes visible | A1, A3 | Placeholder tokens only | 70 s |

Narration: state each expectation before acting. Closing frame: SG exposes only 443 + admin SSH (masked IPs). Post-production checklist: no IPs, tokens, account IDs; captions for status codes; video file storage location not defined in the repo docs (UNVERIFIED; ask Noreen).
