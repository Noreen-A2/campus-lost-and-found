# Azure Report Formatting and Review Checklist (Issue #31)

First draft: Jana + Nour (#44). Final edit: Noreen (#25). Jowairya formats and integrates evidence only; she does not write the report from scratch. **Status:** PENDING REVIEW.

## Formatting
- [ ] 4–6 pages (check final count)
- [ ] Consistent headings, fonts, numbering; title block with course/team
- [ ] Figures numbered, captioned (see template) and referenced in text
- [ ] Comparison table covers compute, networking/security, storage, IAM, pricing/resource management, ease of deployment
- [ ] References/citations formatted consistently
## Screenshot integration
- [ ] Each figure maps to an evidence file in `docs/evidence/azure/`
- [ ] All screenshots redacted
## Consistency
- [ ] Names match plan: `rg-clf-bonus`, `vnet-clf`, `snet-clf-public/private`, `nsg-clf-web`, `vm-clf-app`, `disk-clf-data`, `container lostfound-photos`
- [ ] FastAPI used consistently (never Flask)
- [ ] AWS facts match core report (VPC 10.0.0.0/16 etc.)
## Technical accuracy (ask owners)
- [ ] NSG vs SG statefulness/default rules described correctly
- [ ] SAS vs S3 presigned URL comparison accurate
- [ ] RBAC scope and role names exact
- [ ] Pricing statements come from real notes (#30), not guesses
- [ ] Claims are based on practical observations, as the brief requires
## Final review
- [ ] Noreen approves — PENDING REVIEW
- [ ] No secrets or SAS signatures anywhere
