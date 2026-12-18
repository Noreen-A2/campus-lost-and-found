# docs/docker/

**Owner:** Ali

- `deployment.md`: core Docker Compose stack, local checks and the AWS EC2 operator handoff.
- `optimizations.md`: two measured optimizations with before/after image size (MB), build time and RAM (`docker stats`). The benchmark Dockerfiles are in `benchmarks/`.
- `test-results.md`: recorded local Docker test results.
- `evidence/`: local screenshots and logs from Ali's Docker Desktop runs (live cloud evidence goes in `docs/evidence/`).

Bonus guides are added by the bonus branches:

- `feat/mcp-agent`: `mcp-guide.md` (MCP tools and local MCP stack), `mcp-deployment.md` (HTTPS with Caddy and DuckDNS, production overlay) and `mcp-test-results.md`.
- `feat/azure-bonus`: `azure-deployment.md` (Azure Compose guide with `compose.azure.yaml` and `.env.azure.example`).
