# Azure Demo Video Storyboard (Issue #31)

**Status:** PENDING DEPLOYMENT. No video exists. Target **5–8 min** (plan below ≈ 6:30). Recorded by the Azure Operator environment; Jowairya directs and edits. Delete `rg-clf-bonus` immediately after filming.
**Never show:** keys, connection strings, SAS `sig=`, tokens, passwords, subscription ID. Use pre-set env vars; pause recording for sensitive steps.

| # | Segment | Time | Steps | Grading category shown | Visible outcome |
|---|---|---|---|---|---|
| 1 | Intro | 0:30 | State goals, resources, resource group | — | Overview |
| 2 | Browser access | 1:00 | VM size/OS/region justification; open app; create synthetic report | VM & Docker (1) | App works |
| 3 | VNet and NSG | 1:00 | VNet, public/private subnets, NSG rules, compare to VPC/SG | Networking (1) | Rules visible |
| 4 | Managed Disk + snapshot recovery | 1:30 | Disk attached; data on `/mnt/data`; snapshot; restore; data intact | Storage/persistence (1) | Data survives |
| 5 | Blob + SAS | 1:00 | Upload photo; private container; SAS opens then expires (signature hidden) | Storage (1) | Access works then denied |
| 6 | RBAC | 0:45 | Role assignment and scope; show least privilege | RBAC & CLI (1) | Role listed |
| 7 | Azure CLI | 0:45 | 3+ commands across 2+ services, each explained | RBAC & CLI (1) | Command output |
| 8 | Comparison + close | 0:30 | AWS vs Azure highlights; mention teardown | Comparative analysis (1) | Summary slide |

Pre-record checklist: resources deployed, evidence already captured, terminal font large, notifications off. Post: review frames for secrets; confirm duration 5–8 min; teardown evidence (#15 in checklist).
