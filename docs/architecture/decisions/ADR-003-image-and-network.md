# ADR-003: Base Image and Network Placement

- **Status:** Accepted
- **Date:** 2026-12-19
- **Decision owner:** Noreen, Solution Architect

## Context

The project must remain affordable within Learner Lab
constraints while supporting public application access,
administrative SSH and outbound AWS service access.

## Options considered: base image

| Option | Pros | Cons |
|---|---|---|
| Full Python image | More preinstalled tools and libraries | Larger image and more dependencies |
| Python slim image | Smaller image and reduced unnecessary packages | Some dependencies may require additional installation |

## Options considered: network placement

| Option | Pros | Cons |
|---|---|---|
| Public subnet with IGW | Direct web access and simpler deployment | Requires restrictive security group |
| Private subnet with NAT and separate ingress | Stronger separation from direct internet access | Additional infrastructure and cost |

## Decision

Use python:3.12-slim for FastAPI and postgres:16-alpine
for PostgreSQL.

Install Python dependencies before copying application code
so source-only changes can reuse the dependency build layer.

Run the application as non-root UID 10001.

Deploy EC2 in the public subnet 10.0.1.0/24 of VPC
10.0.0.0/16, with an Internet Gateway.

Reserve private subnet 10.0.2.0/24 for potential expansion.
Do not deploy a NAT Gateway, Elastic IP or S3 Gateway Endpoint
in the core architecture.

Allow public HTTP 80 and administrator-only SSH 22.
Do not publish database port 5432.

## Consequences

- Simpler deployment with fewer managed networking resources.
- Dynamic public IPv4 may change after EC2 stop/start.
- Administrator IP changes require a security group update.
- Core browser traffic is HTTP and must use synthetic data.
- Public IPv4 and other AWS resources may still incur charges.
- Production deployment should consider TLS, stronger ingress
  separation and additional availability controls.

## Implementation evidence

Local prototype measurements recorded in docs/docker/optimizations.md:

- Slim image reduced reported disk usage from 1680 MB to 233 MB.
- Dependency-first Dockerfile reduced mean source-only rebuild
  time from 25.23 seconds to 0.96 seconds.
- These are local prototype results, not EC2 benchmark results.

Final integrated EC2 validation:

- Application image disk usage: 347 MB.
- Non-root user: UID 10001.
- Both containers healthy.
- Live resource queries returned zero NAT Gateways and zero
  Elastic IPs.
- External TCP ports 5432 and 2222 timed out.
- An EC2 host socket inspection showed no listening port 5432.
- Learner Lab restart successfully preserved PostgreSQL data.

## References

1. Docker, Building best practices:
   https://docs.docker.com/build/building/best-practices/
2. AWS, Internet Gateways:
   https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Internet_Gateway.html
3. AWS, NAT Gateways:
   https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html

References accessed 2026-12-19.
