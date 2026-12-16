## Summary
<!-- What does this PR change and why? -->

Closes #

## Branch / area
- [ ] `feat/application`  - [ ] `feat/docker`  - [ ] `infra/network`  - [ ] `infra/storage-iam`
- [ ] `infra/automation`  - [ ] `docs/testing`  - [ ] `feat/azure-bonus`  - [ ] `feat/mcp-agent`  - [ ] other

## How it was tested locally
<!-- e.g. pytest, bash -n, shellcheck, docker build, docker compose up -->

## What the operator must run in the cloud
<!-- Exact commands for Noreen (AWS) or the Azure Operator, required infra.env keys, and expected output. Write "none" if not applicable. -->

## Evidence
<!-- Screenshots or output. Redact account IDs, IPs, tokens, connection strings and SAS signatures. -->

## Checklist
- [ ] Commits follow Conventional Commits; scripts follow CONTRIBUTING §4
- [ ] No `.env`, `infra.env`, keys, tokens, connection strings or real personal data
- [ ] Cloud resources follow `docs/conventions/naming.md` (names and tags)
- [ ] Shared contracts in `docs/integration/shared-configuration.md` respected or updated here
- [ ] Core still starts with plain `docker compose up` and `MCP_ENABLED=false`
- [ ] Docs updated
