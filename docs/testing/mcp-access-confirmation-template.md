# MCP Client Access Confirmation Note (Issue #24)

**Status:** PENDING REVIEW. Pre-filled only with facts reported on 2026-12-17; nothing here confirms remote MCP works.

## Claude
| Field | Entry |
|---|---|
| Client | Claude (web/desktop app) |
| Account requirements | Account able to add custom connector; public HTTPS endpoint later |
| Verification procedure | Open Plugins → Add → custom connector; note plan; check auth options |
| Expected outcome | Custom connector dialog available; one connector allowed (to verify) |
| Actual outcome | Plan reported **Free**; dialog available (screenshot); connector not saved; remote connection not tested; Bearer support unknown |
| Status | READY TO POST |
| Evidence | Connector dialog screenshot (optional, mask before committing); plan self-reported |
| Required follow-up | None for #24; verify auth method and test against live `/mcp` in #40 |

## Codex CLI
| Field | Entry |
|---|---|
| Client | OpenAI Codex CLI |
| Account requirements | ChatGPT sign-in |
| Verification procedure | `codex --version`; sign-in check; `codex mcp --help`; config test |
| Expected outcome | CLI installed, signed in, `mcp` commands present |
| Actual outcome | Reported: installed, ChatGPT sign-in successful, `codex mcp` available (help screenshot). CLI version `codex-cli 0.178.0` (text supplied). Remote connection not tested |
| Status | READY TO POST |
| Evidence | `codex --version` text, help screenshot (optional; mask username); sign-in self-reported |
| Required follow-up | None for #24; test bearer config against live server in #40 |

## Alternative client (only if needed)
Client: ___ · Reason: ___ · Teaching-team approval (date/ref): ___ · Status: BLOCKED until approved

Deliverable: post this note as a comment on GitHub issue #24.

Prepared by: Jowairya · Reviewed by: Noreen — PENDING REVIEW
