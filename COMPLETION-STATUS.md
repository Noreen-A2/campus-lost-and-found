# Jana — Compute & Networking completion status (Plan v2, 16 Dec 2026)

## Prepared in this update
- [x] AWS VPC, public/private subnet, IGW, route-table, security-group and EC2 scripts for Plan v2 (#4–6).
- [x] AWS boundary/network verification scripts.
- [x] Azure SKU precheck, Resource Group/VNet/public+private subnet/NSG, Ubuntu 24.04 VM and verification scripts (#26).
- [x] MCP HTTPS security-group script and DuckDNS handoff/runbook (#33).
- [x] Jana's compute, networking/security and deployment-ease contribution to the AWS vs Azure report (#44).
- [x] Shared AWS configuration and network/compute documentation aligned to Plan v2 CIDRs and private-subnet requirement.
- [x] `infra.env.example` contains placeholders only; no credentials or tokens.
- [x] Bash syntax validation passed for all included shell scripts.

## Still required for full task acceptance
- [ ] Noreen reviews the updated shared configuration and runs AWS provisioning in her Learner Lab account; capture redacted IDs, configuration and boundary-test evidence. Jana does not use or receive AWS credentials.
- [ ] Azure Operator authenticates to the approved student subscription, checks SKU/quota/cost, runs the Azure scripts, and captures evidence under `docs/evidence/azure/`.
- [ ] Ali/Hana deploy the Dockerized application to the Azure VM and verify it in a browser.
- [ ] Nour/Azure Operator complete Managed Disk persistence/snapshot/recovery, Blob upload/retrieval/SAS and RBAC tasks owned by their issues.
- [ ] DuckDNS label is agreed by the team; Jana registers it, Maryam owns IP refresh, Noreen coordinates SG application during MCP sync, Ali configures Caddy, and Jowairya performs external HTTPS tests. The DuckDNS token stays local.
- [ ] Replace report evidence placeholders with observations from actual AWS/Azure runs; Nour adds storage and IAM/RBAC comparison; Noreen performs final edit; Jowairya formats and adds approved screenshots.

## Safe execution boundaries
- AWS live execution belongs only to Noreen, the account owner.
- Azure resources may incur charges. Check subscription, quota and estimated cost before provisioning; delete `rg-clf-bonus` after approved evidence capture.
- Do not commit `infra.env`, `.env`, cloud credentials, SSH private keys, connection strings, API keys or DuckDNS tokens.
- Do not modify Nour's `scripts/setup-data-volume.sh`.
- Syntax checks are not cloud deployment tests; no live AWS/Azure provisioning is claimed by this package.
