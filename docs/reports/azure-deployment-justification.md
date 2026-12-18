# Azure deployment choices and AWS mapping — Issue #26

**Owner:** Jana (Compute & Networking)  
**Azure execution:** approved Azure Operator only  
**Status:** design and scripts prepared; live deployment and evidence are pending.

## VM size justification

The proposed starting size is `Standard_B1s` (burstable, low-cost baseline) for a small course demonstration VM. It is a starting candidate, not a guarantee of availability or sufficient capacity. The operator must use `01-check-vm-skus.sh` in the target subscription and region, then confirm that the SKU has no blocking restrictions and that the subscription has sufficient vCPU quota and credits. If unavailable, select an available B-series size with the lowest suitable cost and record the actual size and reason here before provisioning.

## OS justification

Use **Ubuntu Server 24.04 LTS** (`Ubuntu2404`). It is a supported LTS Linux release and aligns with the team's Linux/Docker deployment workflow. It provides a consistent environment for the application stack and command-line operations. Record the exact image offer/SKU returned by Azure if the alias resolves differently.

## Region justification

Do not hard-code a region before checking the actual student subscription. The Azure Operator should select a region that:
1. is enabled for the subscription;
2. offers the selected B-series SKU without blocking restrictions;
3. has available quota; and
4. gives an acceptable estimated cost and latency for the course demo.

Record the selected `AZ_LOCATION`, SKU availability output, quota check, and cost estimate in `docs/evidence/azure/`. Region selection is therefore an operator decision based on live subscription evidence, not an unverified assumption in this design.

## Network design

| Azure resource | Planned value | Purpose |
|---|---|---|
| Resource Group | `rg-clf-bonus` | Lifecycle boundary; supports one-step teardown |
| VNet | `10.0.0.0/16` | Private address space for the deployment |
| Public subnet | `10.0.1.0/24` | Demo VM subnet with public web access |
| Private subnet | `10.0.2.0/24` | Reserved for private/internal resources |
| NSG | `nsg-clf-web` | Inbound filtering |
| HTTP | TCP 80 from Internet | Browser access to the web app |
| HTTPS | TCP 443 from Internet | TLS web access when configured |
| SSH | TCP 22 from operator IPv4 `/32` only | Restricted administration |

The current VM script places the demo VM in the public subnet. The private subnet is provisioned for the architecture but is not used by this single-VM demo. PostgreSQL must remain internal to the application network and must not receive a public NSG rule.

## AWS-to-Azure terminology mapping

| AWS concept | Azure equivalent | Project use |
|---|---|---|
| VPC | Virtual Network (VNet) | Isolated address space |
| Subnet | Subnet | Public/private segmentation |
| Security Group | Network Security Group (NSG) | Inbound/outbound traffic rules |
| EC2 instance | Azure Virtual Machine | Hosts the application |
| EBS volume | Managed Disk | Persistent VM storage |
| Resource tags | Azure resource tags | Ownership, cost and teardown tracking |
| VPC/EC2 region | Azure region | Resource placement |

AWS Security Groups are stateful and attached to network interfaces/instances; Azure NSGs apply rules at subnet and/or NIC scope. AWS VPC is the virtual network boundary; Azure VNet is the corresponding network boundary.

## Deployment and evidence gate

1. The operator confirms `az login`, active subscription, `AZ_SUBSCRIPTION_ID`, `AZ_LOCATION`, public admin IPv4 `/32`, quota, SKU and cost.
2. Run `01-check-vm-skus.sh`.
3. Run `02-create-network.sh`, then `03-create-vm.sh`.
4. Run `04-verify.sh`; inspect public IP, VNet/subnets and NSG rules.
5. The application owner deploys the agreed Docker Compose stack to the VM. Verify the app's browser URL and `/health` endpoint. A VM existing by itself does **not** satisfy browser reachability.
6. Save redacted CLI output and screenshots under `docs/evidence/azure/`. Do not include credentials, tokens, private keys or connection strings.
7. After the demo/report evidence is collected, the Azure Operator tears down the bonus Resource Group as directed by the deployment plan.

## Current limitation

No live Azure deployment is claimed in this document. SKU, quota, region, cost, public reachability and application health must be confirmed by the Azure Operator and recorded as evidence.
