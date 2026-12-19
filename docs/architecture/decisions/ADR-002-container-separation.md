# ADR-002: Single vs Multiple Containers

- **Status:** Accepted
- **Date:** 2026-12-19
- **Decision owner:** Noreen, Solution Architect

## Context

The system includes a FastAPI application and a PostgreSQL
database. Both must operate within a t3.micro instance
with 1 GiB nominal RAM.

## Options considered

| Option | Pros | Cons |
|---|---|---|
| Single container | Fewer containers to configure | Coupled lifecycles, harder recovery, mixed responsibilities |
| Separate containers | Independent restart, updates and resource limits | Requires service networking and startup coordination |

## Decision

Use Docker Compose with two services:

- FastAPI using python:3.12-slim.
- PostgreSQL using postgres:16-alpine.

Connect both through a dedicated Docker bridge network.

Publish only the application through host port 80.
Keep PostgreSQL port 5432 internal.

Configure health checks, restart policies and service
dependencies.

Memory limits:
- Application: 256 MiB.
- Database: 384 MiB.

## Consequences

The application can be rebuilt without restarting PostgreSQL.
Each service has independent health and restart behavior.

Startup coordination is required because the application
depends on database readiness.

Both services still share one EC2 host, so this is not
host-level high availability.

## Implementation evidence

- T7 observed automatic application recovery in 2 seconds.
- PostgreSQL recovery was verified 15 seconds after termination.
- Reports remained available after recovery.
- Final EC2 validation observed 129.9 MiB application RAM
  and 37.54 MiB database RAM.
- Both containers were healthy.

The memory measurements are snapshots, not load-test results.

## References

1. Docker, Run multiple processes in a container:
   https://docs.docker.com/engine/containers/multi-service_container/
2. Docker, How Compose works:
   https://docs.docker.com/compose/intro/compose-application-model/
3. Docker, Networking in Compose:
   https://docs.docker.com/compose/how-tos/networking/

References accessed 2026-12-19.
