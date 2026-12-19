# HTTPS deployment and operator handoff

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | Task 38

## Local demonstration

Use [the MCP guide](mcp-guide.md) to start the four-service stack. The local Caddyfile uses an internal CA and binds 127.0.0.1:443. The application, MCP and PostgreSQL ports remain unpublished. The Caddy image includes dns.providers.duckdns.

~~~powershell
docker compose -f compose.yaml -f compose.mcp.yaml ps
docker compose -f compose.yaml -f compose.mcp.yaml cp caddy:/data/caddy/pki/authorities/local/root.crt ./local-caddy-root.crt
curl.exe --cacert ./local-caddy-root.crt https://localhost/health
curl.exe --cacert ./local-caddy-root.crt -i https://localhost/mcp
~~~

Expected results are status ok with db ok, and HTTP 401 without a token. The recorded local run used curl -k. The trusted-CA check above is a recommended follow-up. Copy only the public root certificate. Never copy private keys or publish Caddy data.

## Validate without deploying

From the project root in PowerShell, run the existing script in a separate process.

~~~powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\validate-production.ps1
~~~

The script uses temporary placeholders, renders the merged configuration and validates Caddy offline. Its PASS output does not establish DNS ownership, an issued certificate, EBS availability or application readiness.

## Before the AWS operator starts

- Caddy forwards paths other than /mcp to FastAPI, including /api/v1, which requires a Bearer token. Retire all demo credentials.
- Coordinate the deployment window with Noreen. Confirm the correct EBS UUID with Nour, the mounted disk at /mnt/data and the existing /mnt/data/postgres directory. Require the mount before Docker starts after a reboot. Verify a recoverable backup.
- Confirm LabRole, private S3 access and the integrated app configuration. Set POSTGRES_DATA_PATH=/mnt/data/postgres in the private EC2 .env alongside the correct database settings. Set LLM_API_KEY, LLM_MODEL and, for Gemini, LLM_BASE_URL in the same .env for the in-app agent; compose.yaml passes .env to the app. See "LLM provider (OpenAI or Gemini)" below.
- Set DOMAIN_NAME to the assigned DuckDNS hostname without a scheme or path. Update its DNS record to the current EC2 address. Store DUCKDNS_TOKEN and a fresh API_TOKENS_JSON mapping in the protected server environment. Restrict .env permissions to the operator. Never print rendered secrets.
- Allow inbound HTTPS on TCP 443 for the demo. Close public 80, 8000, 8001 and 5432. Preserve the team's approved administrative access. DNS-01 requires outbound DNS and HTTPS access. Keep Caddy data persistent across deployments.
- Confirm available RAM and disk space. The four configured memory limits total 832 MiB. A 1 GiB host needs headroom for the OS, Docker and builds. Prefer prebuilding the custom Caddy image on a compatible machine if compilation exceeds available memory.

## Planned EC2 procedure

Use Bash in the project root. Use the core file, the MCP overlay and the production overlay together. The core-only compose.yaml is a separate deployment. Do not start both stacks against the same database directory.

~~~bash
stack() { docker compose -f compose.yaml -f compose.mcp.yaml -f compose.production.yaml "$@"; }
findmnt --mountpoint /mnt/data
~~~

Confirm the expected disk before continuing. Stop if it differs.

~~~bash
mountpoint -q /mnt/data &&
  test -d /mnt/data/postgres &&
  stack config --quiet &&
  stack up -d --build --wait
stack ps
stack logs --tail=40 caddy
docker stats --no-stream
~~~

From an external client, set DOMAIN_NAME to the approved hostname and run without bypassing TLS validation.

~~~bash
curl -fsS "https://$DOMAIN_NAME/health"
curl -i "https://$DOMAIN_NAME/mcp"
~~~

Verify a trusted certificate, HTTP 200 for health and 401 for missing credentials. Use an authorized MCP client to initialize and call a read tool over HTTPS. Repeat the permission tests. Confirm the public endpoint after any IP change. Save sanitized outputs.

## Recovery and shutdown

For certificate errors check DNS, token access, Caddy logs and the persistent data volume. For 502 errors check app and mcp health and network membership. If rollout fails, stop the new services with stack stop, restore the previous approved configuration and compatible images, then recheck the mount and health. Use stack down for planned removal. Preserve volumes and EBS. Coordinate cloud cleanup with the operator.

Status: local routing and offline configuration checked. Live DNS, public TLS and AWS deployment pending. AI assistance was used to draft this guide.

## LLM provider (OpenAI or Gemini)

The in-app agent uses the OpenAI Python SDK against any OpenAI-compatible endpoint. All values stay in the private server `.env`; the browser never sees them.

| Provider | LLM_BASE_URL | LLM_MODEL | Key |
|---|---|---|---|
| OpenAI (paid) | empty | e.g. `gpt-4o-mini` | OpenAI API key |
| Gemini free tier | `https://generativelanguage.googleapis.com/v1beta/openai/` | `gemini-3.5-flash-lite`, with `LLM_FALLBACK_MODELS=gemini-3.1-flash-lite` (both stable, function calling, low latency) | Google AI Studio API key |

~~~bash
# On EC2, edit the private .env (never commit it), then recreate only the app container
chmod 600 .env
grep -c '^LLM_API_KEY=.\+' .env          # prints 1; never print the value
stack up -d --no-deps --force-recreate app
stack logs --tail 50 app | grep -iE 'error|llm' || true
~~~

Gemini notes:

- Free-tier requests may be used by Google to improve its products. Demo with synthetic reports only. `LLM_REDACT_PERSONAL_DATA=true` (default) also strips contact notes, emails and phone numbers from tool output before it is sent; the Tool Call Trace in the UI still shows the full result to the token holder.
- Free-tier limits are per Google Cloud project and low. A 429 is retried at most `LLM_MAX_RETRIES` times (default 1), and only when Google's `Retry-After` fits inside the remaining deadline; otherwise the assistant shows "rate limit or free-tier quota was reached" and returns HTTP 429. Timeouts are never retried. Daily quotas reset at midnight Pacific time.
- Latency: Gemini 3+ models always think. The app sends `reasoning_effort=low` to Gemini unless `LLM_REASONING_EFFORT` says otherwise (`minimal` is rejected by some models, e.g. gemini-3.8-flash). The whole request stops after `ASSISTANT_DEADLINE_SECONDS` (default 45) with HTTP 504 and the steps that did finish; the page waits 75 s and shows a timeout message.
- Timings: each AI step, tool call and request is logged as `assistant llm ...`, `assistant tool ...` and `assistant request ...` with durations, counts, token usage and status only (no messages, arguments, results, tokens or keys). View them with `stack logs app | grep assistant`.
- Tool schemas are reduced to the JSON Schema subset Gemini accepts (no `title`/`default`, Optional fields as plain types, `date` format moved into the description). Gemini thought signatures on tool calls are replayed unchanged, which Gemini 3+ models require for multi-step tool use.
- `MCP_ENABLED=false` (core) never loads the agent, so no LLM variable is needed.
- Availability: on 2026-12-19 `gemini-3.8-flash` returned HTTP 500 and 20-second timeouts on the free tier even for a one-word prompt, while `models.list` worked (key and network fine). If the primary model fails before any tool runs, the models in `LLM_FALLBACK_MODELS` are tried in order. If all fail, the assistant returns 503 (or 504 at the deadline) with a link to the public Browse search for the user's main keyword. That link needs no token and shows only public data.

## Guest read-only mode (optional)

Set `ASSISTANT_PUBLIC_READONLY_ENABLED=true` to let visitors use `/assistant` without a token.

- The page defaults to guest mode and calls `POST /assistant/guest-chat`. A "Use Bearer Token (Student / Coordinator)" toggle switches to `POST /assistant/chat`, which still returns 401 without a valid token.
- The server uses the `readonly` token from `API_TOKENS_JSON` for MCP. It is never sent to the browser, logged or returned. Without such a token, guest chat returns 503.
- Guests are offered only `ASSISTANT_GUEST_TOOLS` (default `search_reports,get_report_details`), and `/api/v1` still enforces the readonly role (403 on writes, contact and owner fields redacted).
- Limits: 500 characters, 3 AI rounds, 4 tool calls; 4 requests/min and 20/hour per IP, 10/min overall (429 with `Retry-After`). The IP is the right-most `X-Forwarded-For` entry added by Caddy; only Caddy can reach the app in the MCP overlay. Counters are in memory and reset on restart.
- External MCP clients are unchanged: `/mcp` still requires a Bearer token.
