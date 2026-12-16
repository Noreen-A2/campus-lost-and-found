# docs/security/ — MCP security audit

**Owner:** Nour · **Milestone:** M6 (and M7 final audit)

Audit checklist (record findings and evidence in `mcp-security-audit.md`):

- [ ] Every `/api/v1/*` and `/mcp` request without a valid Bearer token returns 401
- [ ] Tokens map to distinct roles (`readonly`, `student_a`, `student_b`, `coordinator`); cross-user writes return 403
- [ ] `readonly` responses redact `contact_note`
- [ ] Server-side validation of types, lengths, allowed values and ownership
- [ ] MCP container has no database credentials and makes no direct DB connections
- [ ] PostgreSQL and MCP ports unpublished; SG exposes only 443 + admin /32 SSH
- [ ] Tool-call logs contain no tokens
- [ ] Agent treats tool output as untrusted (prompt-injection test)
- [ ] No secrets in the repository history (`git log -p` / secret scan) or in screenshots/videos
