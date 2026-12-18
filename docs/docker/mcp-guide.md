# MCP server guide

Campus Lost and Found | CSE363 | Ali Hassan Hezema (23101422) | Task 36

## What runs locally

Caddy forwards HTTPS requests for /mcp to the Python MCP server on port 8001. The server exposes four typed tools over Streamable HTTP. It forwards the caller's Bearer header to FastAPI at http://app:8000/api/v1. Only FastAPI shares the database network. The mock reports and ownership map live in memory and reset when the app restarts. The PostgreSQL persistence test is separate.

## Start the local stack

From the project root, follow [the deployment guide](deployment.md) for database settings. Set API_TOKENS_JSON in the private .env to a JSON object mapping unique token strings to readonly, student_a, student_b and coordinator. Use disposable local credentials. Both app and mcp receive the same mapping. Keep credentials out of screenshots and source control.

~~~powershell
docker compose -f compose.mcp.yaml config --quiet
docker compose -f compose.mcp.yaml up -d --build --wait
docker compose -f compose.mcp.yaml ps
~~~

Connect a Streamable HTTP client to https://localhost/mcp with the local Caddy CA trusted by that client. Supply Authorization as Bearer followed by a space and the test token. Initialize the client, list tools and call them with the arguments below. The internal URL http://mcp:8001/mcp is for services on mcp_network only.

## Tool contract

| Tool | Arguments | FastAPI operation |
|---|---|---|
| search_reports | keyword (string) | GET /api/v1/reports?keyword=wallet |
| get_report_details | report_id (integer) | GET /api/v1/reports/{report_id} |
| create_report | title, description, location, report_type (lost or found) | POST /api/v1/reports |
| mark_report_claimed | report_id (integer) | PATCH /api/v1/reports/{report_id}/claim |

Example tools/call payload for a student account

~~~json
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"create_report","arguments":{"title":"Missing AirPods","description":"White case","location":"Main Library","report_type":"lost"}}}
~~~

## Repeatable checks

1. With readonly, search for wallet and retrieve report 2. Expect Black Wallet and Blue Backpack on a fresh mock.
2. With student_a, create the sample report and record its returned ID. Avoid hardcoding the ID.
3. With student_b, attempt to claim that open report. Expect a tool error containing 403. Confirm the report remains open.
4. With student_a, claim that same report. Read it again and verify claimed.
5. With readonly, attempt creation. Expect 403. Missing or unknown tokens should return HTTP 401 at the MCP boundary.
6. Review docker compose -f compose.mcp.yaml logs --tail=50 mcp privately. Record tool, caller role and upstream status only. A successful HTTP exchange can still contain isError=true when FastAPI refuses the operation.

## Integration boundary

The mock write routes enforce ownership. Its direct GET routes do not require authentication. Replace the mock with the scoped application API before public exposure. Confirm read permissions, contact redaction, ownership and coordinator policy with the application team. Repeat tests with the final API and real clients. The TCP health probe checks only that the port accepts connections.

See [test results](mcp-test-results.md) and [HTTPS deployment](mcp-deployment.md).

AI assistance was used to draft this documentation.
