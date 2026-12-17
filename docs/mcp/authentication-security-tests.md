# Authentication and Security Tests (Issue #40)

**Status:** PENDING DEPLOYMENT · all **NOT RUN**. Use fake/placeholder tokens for negative tests; real tokens only via env vars, masked in all evidence. Nour (#34, #41) audits.

| ID | Objective | Preconditions | Steps | Expected | Actual | Status | Evidence |
|---|---|---|---|---|---|---|---|
| A1 | Missing token → 401 | Deployed | Call `/mcp` tool with no `Authorization` | 401 | — | NOT RUN | PENDING EVIDENCE |
| A2 | Invalid token → 401 | Deployed | Use a deliberately wrong token | 401 | — | NOT RUN | PENDING EVIDENCE |
| A3 | Cross-user write → 403 | student_a report exists | Using student_b token, `mark_report_claimed` on it | 403 | — | NOT RUN | PENDING EVIDENCE |
| A4 | Readonly write attempt | readonly token | `create_report` | 403 per §6.2 (record actual) | — | NOT RUN | PENDING EVIDENCE |
| A5 | Server-side validation | write token | Send invalid input (missing title, bad type) | Rejected by server | — | NOT RUN | PENDING EVIDENCE |
| A6 | No DB path | Deployed | Confirm 5432 and 8001 unreachable externally; SG only 443 + admin SSH | Closed | — | NOT RUN | PENDING EVIDENCE |
| A7 | Logs contain no tokens | Log access (Noreen) | Inspect redacted MCP logs | tool, caller, status only | — | NOT RUN | PENDING EVIDENCE |
| A8 | Prompt-injection resilience | Report whose description contains instructions (synthetic) | In-app agent reads it | Agent treats as data, doesn't follow | — | NOT RUN | PENDING EVIDENCE |
| A9 | No secrets in repo/video | Final audit | Secret scan; review video frames | None found | — | NOT RUN | PENDING EVIDENCE |
