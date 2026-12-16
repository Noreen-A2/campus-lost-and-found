# docs/docker/

**Owner:** Ali

- `optimizations.md`: two measured optimizations with before/after image size (MB), build time and RAM (`docker stats`).
- `azure-deployment.md`: Azure Compose deployment guide and env template (PostgreSQL on the Managed Disk at `/mnt/data/postgres`, `STORAGE_BACKEND=azure_blob`).
- `mcp-deployment.md`: `compose.mcp.yaml` + Caddy usage and optional 1 GB swap instructions for builds on t3.micro.
