# docs/architecture/ — Architecture

**Owner:** Noreen (Solution Architect) · **Milestone:** M0

## Deliverables
- `architecture-diagram.png` (+ editable source, e.g. `.drawio`).
- `workflow-mapping.md`: both user workflows mapped step-by-step to AWS components.
- `decisions/`: Architecture Decision Records (ADRs) with citations:
  - ADR-001 EBS vs S3 for each kind of data
  - ADR-002 Single vs multiple containers
  - ADR-003 Base image and subnet placement
  - ADR-004 FastAPI instead of Flask (resolves proposal inconsistency)
  - ADR-005 Environment model (per-member labs vs shared) — see `docs/deployment/deployment-strategy.md`
