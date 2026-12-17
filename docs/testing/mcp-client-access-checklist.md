# MCP Client Access Checklist (Issue #24)

**Branch:** `docs/testing` · **Blocks:** #40 · **Status:** READY TO POST to issue #24 (Jowairya: no further screenshots needed). Closing the issue is the team's/Noreen's decision; nothing here marks it complete. Acceptance (issue #24): both clients confirmed, or an approved alternative recorded; deliverable is the confirmation note posted as a comment on the GitHub issue.

## Observations supplied by Jowairya (2026-12-17)
| Item | Reported | Backed by screenshot? | Verified further? |
|---|---|---|---|
| Claude plan | Free | No (plan name not visible) | No screenshot required (team decision); self-reported |
| Custom connector option | Available | **Yes** – "Add custom connector" dialog with a Server URL field and an "Anthropic hasn't verified" warning | Dialog opened only; **no connector saved** |
| Remote MCP connection (Claude) | Not tested | — | PENDING DEPLOYMENT |
| Codex CLI installed | Successful; `codex --version` → `codex-cli 0.178.0` (text supplied) | No screenshot of this command | No screenshot required (team decision) |
| Codex model/plan label | "GPT-6-Luna (ChatGPT Free)" (earlier note) | No | Model/plan label only; CLI version is 0.178.0 |
| ChatGPT sign-in | Successful | No | No screenshot required (team decision); self-reported |
| `codex mcp` availability | Available | **Yes** – `codex mcp --help` lists `list, get, add, remove, login, logout` | — |
| Remote MCP connection (Codex) | Not tested | — | PENDING DEPLOYMENT |

## Checklist
### A. Claude
- [x] 1. Plan recorded as Free (self-reported; no screenshot required).
- [x]* 2. Custom connector availability: dialog visible (screenshot supplied) — *PENDING REVIEW*.
- [ ] 3. Ability to add a custom connector: requires a reachable HTTPS URL. Issue #24 states the Free plan allows one connector; not yet exercised (no connector saved).
- [ ] 4. **Authentication capability check:** the dialog shows only *Server URL*. Confirm (e.g. via "Learn more"/advanced options) whether Claude can send a static `Authorization: Bearer` token. **UNVERIFIED RISK:** the project's per-user Bearer design may not be configurable in the Claude UI. Escalate to Noreen, Ali, Hana early if not.
- [ ] 5. Note: Anthropic shows an "unverified connector" warning; acceptable for a student server, mention in README.

### B. Codex CLI
- [x]* 1. `codex --version` = `codex-cli 0.178.0` (text supplied; no screenshot required).
- [x]* 2. `codex mcp --help` shows MCP management commands (screenshot).
- [x] 3. ChatGPT sign-in successful (self-reported; no screenshot required).
- [ ] 4. Confirm config location `~/.codex/config.toml` exists/creatable and `bearer_token_env_var` is accepted (plan §4.7). Windows path equivalent **UNVERIFIED**.
- [ ] 5. Free-plan limits on Codex usage — **UNVERIFIED**.

### C. Alternative client (if Codex unavailable)
1. Document the failure (redacted). 2. Request approved alternative from the teaching team early (plan §9). 3. Record the response and approved client name. 4. Update `mcp-dependency-matrix.md` and test cases.

## Evidence
Store in `docs/evidence/mcp/`: named `<issue-or-test-id>-<short-name>-<yyyymmdd>.<ext>`, optional: `24-claude-add-connector-dialog-20261217.png`, `24-codex-mcp-help-20261217.png`. The two uploaded screenshots are unredacted originals; the Codex one shows a local Windows username path (`C:\Users\...`) — **crop or mask before committing**.
