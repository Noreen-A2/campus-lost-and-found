# docker/ — Container build and Compose

**Owner:** Ali (Docker & Deployment) · **Milestone:** M2–M3

## Deliverables
- `app/Dockerfile` (or `docker/app.Dockerfile`): multi-stage, slim base, non-root user, port 8000, `HEALTHCHECK`.
- `.dockerignore` in the build context.
- `compose.yaml` in the repository root: `app` + `db` services, internal `backend` network, health checks, `restart: unless-stopped`, memory limits, bind mount `${POSTGRES_DATA_DIR}:/var/lib/postgresql/data`.
- `docker/optimizations.md`: two measured image/runtime optimizations with before/after numbers (image size, build time, memory usage).

## Must follow
- Only `app` publishes a port (`${HOST_HTTP_PORT}:8000`). PostgreSQL 5432 is never published.
- No secrets in images or build args; everything comes from `.env` at runtime.
