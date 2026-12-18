# docs/docker/

**Owner:** Ali

- `deployment.md`: core Docker Compose stack, local checks and the AWS EC2 operator handoff.
- `optimizations.md`: two measured optimizations with before/after image size (MB), build time and RAM (`docker stats`). The benchmark Dockerfiles are in `benchmarks/`.
- `azure-deployment.md`: Azure Compose deployment guide (`compose.azure.yaml`, `.env.azure.example`; PostgreSQL on the Managed Disk at `/mnt/data/postgres`, `STORAGE_BACKEND=azure_blob`).
- `mcp-guide.md`: MCP server tools, local MCP stack (`compose.yaml` + `compose.mcp.yaml`) and repeatable checks.
- `mcp-deployment.md`: HTTPS with Caddy and DuckDNS, production overlay (`compose.production.yaml`) and EC2 procedure.
- `test-results.md`: recorded local Docker and MCP test results.
- `evidence/`: local screenshots and logs from Ali's Docker Desktop runs (live cloud evidence goes in `docs/evidence/`).
