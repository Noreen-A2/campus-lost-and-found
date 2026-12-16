# Jana networking deliverables — validation report

**Basis:** `CSE363_Full_Project_Plan_v2.pdf`, dated 16 December 2026.

## Changes aligned to the new plan
- AWS CIDRs are `10.0.0.0/16`, `10.0.1.0/24` public and `10.0.2.0/24` private, in `us-east-1a`.
- Both AWS subnets are created. Only the public subnet has a default route to the IGW; the private subnet has no IGW/NAT default route.
- EC2 uses Ubuntu 24.04 LTS, `t3.micro`, encrypted 16 GiB gp3 root, IMDSv2 required with hop limit 2, and `LabInstanceProfile`; public ingress is TCP 80 and SSH is administrator `/32` only. No public 5432/8000, NAT Gateway or Elastic IP is configured.
- Azure uses `rg-clf-bonus`, a separate `10.0.0.0/16` VNet with public and private subnets, NSG HTTP/HTTPS and administrator `/32` SSH, and Ubuntu 24.04 VM.
- MCP network script allows TCP 443 and administrator `/32` SSH; DuckDNS registration/token and Caddy deployment remain coordinated handoffs.
- Shared integration/network documentation now matches Plan v2 rather than the superseded older CIDR values.

## Validation performed
- `bash -n` passed for every shell script in this package.
- File and documentation consistency checks performed against Plan v2.
- No live AWS or Azure login, provisioning, quota, DNS, reachability or browser-app test was performed in this environment.
- No secrets, actual `infra.env`, SSH private key or DuckDNS token are included.

## Required before acceptance
Noreen must run and capture AWS evidence; the Azure Operator must run and capture Azure evidence; Ali/Hana must deploy the app to Azure; team owners must complete DuckDNS/Caddy/MCP integration; Nour must add storage/IAM comparison; Noreen must final-edit the report and Jowairya must format it and add evidence.
