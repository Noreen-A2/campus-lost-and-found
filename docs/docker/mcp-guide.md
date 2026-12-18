# MCP server guide

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | Task 36

## What runs locally

Caddy forwards HTTPS requests for /mcp to the Python MCP server on port 8001. The server exposes four typed tools over Streamable HTTP. It forwards the caller's Bearer header to FastAPI at http://app:8000/api/v1. Only FastAPI shares the database network. Reports, ownership (owner_id) and claims are stored by the application in PostgreSQL.

## Start the local stack

From the project root, follow [the deployment guide](deployment.md) for database settings. Set API_TOKENS_JSON in the private .env to a JSON object mapping unique token strings to readonly, student_a, student_b and coordinator. Use disposable local credentials. Both app and mcp receive the same mapping. Keep credentials out of screenshots and source control.

~~~powershell
docker compose -f compose.yaml -f compose.mcp.yaml config --quiet
docker compose -f compose.yaml -f compose.mcp.yaml up -d --build --wait
docker compose -f compose.yaml -f compose.mcp.yaml ps
~~~

Connect a Streamable HTTP client to https://localhost/mcp with the local Caddy CA trusted by that client. Supply Authorization as Bearer followed by a space and the test token. Initialize the client, list tools and call them with the arguments below. The internal URL http://mcp:8001/mcp is for services on mcp_network only.

## Tool contract

| Tool | Arguments | FastAPI operation |
|---|---|---|
| search_reports | keyword (string) | GET /api/v1/reports?q=wallet |
| get_report_details | report_id (integer) | GET /api/v1/reports/{report_id} |
| create_report | title, description, campus_location, item_date (YYYY-MM-DD), report_type (lost or found), optional contact_note | POST /api/v1/reports |
| mark_report_claimed | report_id (integer) | POST /api/v1/reports/{report_id}/claim |

Example tools/call payload for a student account

~~~json
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"create_report","arguments":{"title":"Missing AirPods","description":"White case","campus_location":"Main Library","item_date":"2026-12-15","report_type":"lost"}}}
~~~

## Repeatable checks

1. With readonly, search for a keyword from a synthetic report and retrieve that report by ID. Expect contact_note and owner_id to be absent for readonly.
2. With student_a, create the sample report and record its returned ID. Avoid hardcoding the ID.
3. With student_b, attempt to claim that open report. Expect a tool error containing 403. Confirm the report remains open.
4. With student_a, claim that same report. Read it again and verify claimed.
5. With readonly, attempt creation. Expect 403. Missing or unknown tokens should return HTTP 401 at the MCP boundary.
6. Review docker compose -f compose.yaml -f compose.mcp.yaml logs --tail=50 mcp privately. Record tool, caller role and upstream status only. A successful HTTP exchange can still contain isError=true when FastAPI refuses the operation.

## Integration boundary

The application's /api/v1 (Hana, #35) enforces Bearer authentication, ownership, coordinator claims and contact redaction, and is served only when MCP_ENABLED=true, which compose.mcp.yaml sets. The tool contract was checked locally against that API: reads, 201 create, 403 for readonly writes and cross-user claims, 404 for missing reports and 401 for missing or invalid tokens. Repeat the tests in the full Compose stack and with real clients. The TCP health probe checks only that the port accepts connections.

See [test results](mcp-test-results.md) and [HTTPS deployment](mcp-deployment.md).

AI assistance was used to draft this documentation.
