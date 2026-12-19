# AI-Assistance Declaration

**Project:** Campus Lost and Found, CSE363 Cloud Computing
**Covers:** the repository at `main` `d560bd1` and the submission documents (technical report, README, presentation)
**Status:** DRAFT. Sections 1 to 3 are based on evidence in the repository. Section 4 must be completed by each member before submission.

## 1. Summary

The team used generative AI tools as programming and writing assistants. AI tools did not run anything in the AWS account: every live AWS step, every test on EC2 and every MCP client test (web assistant, Claude connector, Codex CLI) was performed by Noreen, and the evidence logs come from those runs. Every AI-produced change reached `main` only through a pull request reviewed and merged by Noreen.

| Tool | Used by | Used for |
|---|---|---|
| Claude Code (Anthropic, Claude Opus models) | Noreen; commits also on Hana's, Nour's and Ali's branches (section 2) | Repository scaffolding and issue set, plan v2 formatting, code review fixes, storage-script fixes, aligning the Docker and MCP stack with `/api/v1`, frontend redesign, ops-script fixes, MCP provider support, latency fixes, failover and guest mode (prepared as patches that Noreen applied and tested), documentation, and these final submission documents |
| ChatGPT (OpenAI) | Ali (stated in `docs/docker/optimizations.md`); Noreen (stated in `docs/evidence/mcp/live-validation-20261220.md`) | Docker configuration, benchmark procedure and report drafting (Ali); implementation, debugging and review during the MCP work (Noreen); the evidence folder, screenshots and HTML gallery are being prepared with ChatGPT |
| Other AI assistance, unnamed | Ali | `docs/docker/deployment.md`, `mcp-deployment.md`, `mcp-guide.md`, `mcp-test-results.md` and `test-results.md` each state that AI assistance was used to draft or organize them |
| LLM inside the product | — | The `/assistant` feature calls an LLM (Gemini free tier in the demo) at run time. This is part of the application, not assistance in writing it |

## 2. Commits written by an AI tool

### 2.1 Commits authored by Claude Code (18 on `main`)

| Commit | Merged through | Change |
|---|---|---|
| `fae3927`, `e2b41fd` | PR #49 (Hana's app) | Review fixes on the core scaffold; tolerate a missing agent module |
| `11f36a3`, `07d6142`, `c0a365f`, `a565df9`, `cd92e76`, `39bf816`, `d1d30fd` | PR #52 (Nour's storage) | Shebang and shellcheck fixes, zero-static-key S3 proof, PR 48 review fixes, interim MCP security audit and final-audit procedure; Azure items later moved off `main` |
| `0b6d816` | PR #53 | CODEOWNERS change so `main` needs Noreen's approval |
| `77c88a0`, `ac50ad7`, `078a4f7` | PR #55 (Ali's Docker) | Align Ali's Docker and MCP stack with the application and the `/api/v1` contract; move bonus files to their branches |
| `a83b095` | PR #57 | Frontend redesign (navy and teal theme, Inter font, responsive layouts) |
| `cce6f65`, `c5e7a26` | PRs #59, #60 | Teardown and restore fixes found during Noreen's live runs |
| `275e7a3`, `ff74750` | PR #46 | MCP security audit document; MCP server and overlays aligned with `/api/v1` |

### 2.2 Commits by members that carry a Claude co-author trailer (7)

| Commit | Author | Change |
|---|---|---|
| `b3d70ec`, `db1856a`, `675600a`, `e789ab5`, `20b2612` | Noreen | Initial repository setup and coordination documents, CODEOWNERS, plan v2 and ownership rebalancing |
| `e9a69b4`, `cc54c74` | Ali | Docker, Compose, Caddy and MCP server work, imported into the repository in two commits |

### 2.3 Patches prepared with Claude and committed by Noreen

`f089179` (Gemini provider support), `95064ae` (latency and date validation), and `b1ad283` (model failover and guest mode with redesigned assistant UI) on PR #46 were prepared as patches in Claude sessions (`patches/mcp-gemini-llm-base-url.patch`, `mcp-latency-nav-dates.patch`, `mcp-failover-guest-mode.patch` in the project files). Noreen applied them, deployed them on EC2 and tested them live. They carry no co-author trailer, so they are declared here.

### 2.4 Submission documents

The final technical report, this README revision, the requirements audit, the verification status, the issue review, the contribution log and the presentation outline were drafted by Claude from the repository, the Git history, the evidence logs and the course documents, then reviewed by Noreen. The checks listed as "repository checks" in the verification status were re-run by Claude on 19 December 2026 in a cloud sandbox (local pytest, local MCP stack, fresh-clone Docker build, gitleaks, `bash -n`); none touched AWS.

## 3. How AI output was checked

- **Tests.** The 68-test pytest suite and the T1 to T8 live scripts were run on the final code; the MCP features were tested live from three clients.
- **Review.** Every change went through a pull request; `main` requires Noreen's approval (CODEOWNERS).
- **Live evidence.** Results in the report come from logs of real runs, not from AI summaries. Where a figure came from a local prototype (the Docker benchmarks), the report says so.
- **Secrets.** gitleaks over the full history found no secrets; AI tools never received AWS credentials, Bearer tokens or API keys.
- **Accountability.** The team is responsible for all submitted work and can explain any part of it.

## 4. Member statements (to complete before submission)

Each member writes one line: which AI tools they used, for what, and what they wrote or decided themselves. Write "None" if no AI tool was used.

| Member | Statement |
|---|---|
| Noreen | |
| Jana | |
| Nour | |
| Hana | |
| Ali | |
| Maryam | |
| Jowairya | |
