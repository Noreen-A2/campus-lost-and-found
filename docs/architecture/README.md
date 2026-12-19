# docs/architecture/

**Owner:** Noreen (Solution Architect)

| Deliverable | Milestone |
|-------------|-----------|
| Core AWS diagram (10.0.0.0/16, 10.0.1.0/24, 10.0.2.0/24, us-east-1a, EC2 t3.micro, IMDSv2 hop 2, FastAPI + PostgreSQL 16, 5 GB encrypted EBS + snapshot, private versioned S3 + optional Gateway Endpoint, LabInstanceProfile) | M0 |
| `workflow-mapping.md`: submit/update and search/match mapped to AWS | M0 |
| ADR-001 EBS vs S3, ADR-002 single vs multiple containers, ADR-003 base image and subnet placement (cited) | M0–M1 |
| ADR-004 FastAPI instead of Flask (done) | M0 |
| Azure architecture diagram | Under consideration (Azure bonus is individual); not in this submission |
| MCP & AI Agent diagram (SG 443 + admin SSH, Caddy, internal MCP, FastAPI API, unpublished PostgreSQL, 3 clients, Bearer auth boundaries): [`mcp-agent-architecture.png`](mcp-agent-architecture.png), source [`mcp-agent-architecture.dot`](mcp-agent-architecture.dot) | M6 (done) |

Keep editable sources next to exported PNGs. Both diagrams are Graphviz: `dot -Tpng <name>.dot -o <name>.png`.
