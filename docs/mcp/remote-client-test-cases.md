# Remote Client Test Cases (Issue #40)

**Status:** PENDING DEPLOYMENT · all **NOT RUN** · Run by Jowairya from her laptop against `https://<domain>/mcp`. Tokens come from env vars; never displayed. Evidence → `docs/evidence/mcp/` (redacted).

| ID | Objective | Preconditions | Dependencies | Steps | Expected result | Actual | Status | Evidence | Bug |
|---|---|---|---|---|---|---|---|---|---|
| R1 | In-app `/assistant` works | `MCP_ENABLED=true`, LLM key set | #37, #36, #38 | Open `/assistant`; ask to find a report | Tool Call Trace shows tool calls; answer from data | — | NOT RUN | PENDING EVIDENCE | — |
| R2 | In-app multi-step task | R1 ok | #37 | Ask: search items, open one, then mark claimed (as permitted user) | Ordered trace: search → details → claim | — | NOT RUN | PENDING EVIDENCE | — |
| R3 | Claude connector discovery | Connector added | #24, #36, #38 | Add connector; list tools | 4 tools visible | — | NOT RUN | PENDING EVIDENCE | — |
| R4 | Claude read tool | R3 | #36 | Ask Claude to search reports | Results returned | — | NOT RUN | PENDING EVIDENCE | — |
| R5 | Claude write tool | R3, write-capable token | #36 | Create synthetic report | Created; owner = caller | — | NOT RUN | PENDING EVIDENCE | — |
| R6 | Codex discovery | Config set | #24 | `codex mcp list`; `/mcp` in session | Server and 4 tools shown | — | NOT RUN | PENDING EVIDENCE | — |
| R7 | Codex multi-step | R6 | #36 | Prompt a search then details | Both tools called | — | NOT RUN | PENDING EVIDENCE | — |
| R8 | Read/write permission split | tokens for readonly, students | #35, #36 | Try writes with readonly token | Write refused: 403 for unauthorized writes (§6.2); record actual | — | NOT RUN | PENDING EVIDENCE | — |
| R9 | Contact redaction | readonly token | #35 | Read report with contact_note | Field redacted | — | NOT RUN | PENDING EVIDENCE | — |
| R10 | Public endpoint shape | Deployed | #38 | Check HTTPS 443, no custom port | Works on 443; HTTP/other ports closed | — | NOT RUN | PENDING EVIDENCE | — |
| R11 | All three clients use the same MCP server (issue #40 acceptance) | R1, R3, R6 done | #36, #38 | Compare endpoint and tool list seen by the in-app agent, Claude and Codex | Same server, same 4 tools | — | NOT RUN | PENDING EVIDENCE | — |

Authentication cases (401/403) are in `authentication-security-tests.md`.
