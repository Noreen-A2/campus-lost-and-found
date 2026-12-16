# AWS vs Azure — Jana's draft contribution (Issue #44)

**Status: engineering draft; not final report.** This contribution covers compute, networking/security and ease of deployment. It intentionally does not invent hands-on results. Replace every `Pending evidence` item after the approved AWS/Azure runs. Nour adds storage and IAM/RBAC; Noreen performs the final edit; Jowairya formats the report and adds approved screenshots.

## 1. Compute

| Dimension | AWS design | Azure design |
|---|---|---|
| Service | Amazon EC2 | Azure Linux Virtual Machine |
| OS | Ubuntu Server 24.04 LTS | Ubuntu 24.04 LTS |
| Proposed size | `t3.micro` | `Standard_B1s` candidate; subject to SKU restrictions and quota |
| Region/AZ | `us-east-1`, `us-east-1a` | `eastus` candidate; confirm subscription availability |
| OS disk | 16 GiB encrypted gp3 | Azure-managed OS disk; current script requests 30 GiB Standard_LRS |
| Identity | `LabInstanceProfile` / `LabRole` | Azure VM identity/RBAC to be coordinated with Nour and Maryam |

Both designs use small burstable VM/instance families for a low-traffic demonstration. AWS `t3.micro` and Azure `Standard_B1s` are not identical SKUs; the final comparison must state actual vCPU, RAM, quota and observed performance for the selected resources.

**Pending evidence:** actual Azure SKU/quota output, selected VM size, region, successful VM state, public IP and browser test after the application is deployed by Ali/Hana.

## 2. Networking and security

| Dimension | AWS | Azure |
|---|---|---|
| Isolated network | VPC | VNet |
| Segmentation | Public and private subnets | Public and private subnets |
| Network filtering | Security Group attached to EC2/ENI | Network Security Group associated with subnet/NIC |
| Web access | TCP 80 public for core app | TCP 80/443 public as required by the Azure bonus/app design |
| Admin access | TCP 22 from approved team IPv4 `/32` | TCP 22 from Azure operator IPv4 `/32` |
| Database/app internals | No public 5432 or 8000 | No direct public database/application-internal ports |
| Cost controls | No NAT Gateway or Elastic IP | Confirm public IP/VM/disk costs; delete bonus Resource Group after evidence |

AWS Security Groups are stateful instance/network-interface controls. Azure NSGs are stateful filtering rules that can be associated with a subnet or network interface. Both designs follow least exposure: allow only required web traffic and restrict SSH to a single administrator `/32`.

**Configuration basis:** This draft and the accompanying scripts follow the Full Project Plan v2 dated 16 December 2026. AWS uses VPC `10.0.0.0/16`, public subnet `10.0.1.0/24`, and private subnet `10.0.2.0/24` in `us-east-1a`; the private subnet has no default internet route. Azure uses a separate bonus VNet `10.0.0.0/16` with public and private subnets. These are separate cloud environments, so their address spaces do not overlap within one routed network. The repository shared contract is updated by this deliverable to match Plan v2. Noreen reviews the shared-contract change as Solution Architect before live AWS execution.

**Pending evidence:** actual VPC/VNet/subnet IDs and prefixes, route table/IGW or Azure NSG rules, public HTTP test, restricted SSH test, and proof that 5432/8000 are not publicly reachable.

## 3. Ease of deployment

The AWS workflow uses AWS CLI and parameterized Bash scripts. The operator must have an active Learner Lab session and use the approved `LabInstanceProfile`; all live AWS steps are run by Noreen. The Azure workflow uses Azure CLI and a single Resource Group (`rg-clf-bonus`); the Azure Operator must authenticate, select the student subscription, verify SKU restrictions/quota and cost, then run the scripts in order.

The same general workflow is used in both environments: configure local-only variables, create network resources, create the VM, inspect resulting resources and collect redacted evidence. Azure requires an additional explicit subscription/quota check; AWS execution is centralized in Noreen's account. Actual setup time and friction must be measured during the runs rather than estimated in this draft.

**Pending evidence:** observed setup duration, authentication steps, permission/quota errors, commands requiring manual intervention, and final verification output for both clouds.

## 4. Evidence checklist for this contribution

- [ ] AWS VPC, public/private subnet policy, IGW, public/private route tables and SG evidence (Noreen).
- [ ] AWS EC2 details: Ubuntu 24.04, `t3.micro`, AZ, encrypted 16 GiB gp3 root, IMDSv2 and `LabInstanceProfile` (Noreen).
- [ ] AWS boundary checks and approved public HTTP/SSH tests (Noreen/Jana).
- [ ] Azure SKU restriction/quota output, VNet/subnets, NSG rules, VM details and browser app screenshot (Jana/Ali/Hana).
- [ ] Actual region/SKU/cost notes; separate estimates from billed usage.
- [ ] Add Nour's storage and IAM/RBAC comparison; Noreen final edit; Jowairya formatting/screenshots.

## 5. References within the project

- Project Plan v2, Sections 4.2 and 7.
- `scripts/aws/network/` and `scripts/azure/network/` runbooks.
- `docs/integration/shared-configuration.md` (updated in this patch to match Plan v2; owner Noreen).
- `docs/deployment/network-and-compute.md` (existing network/compute notes; reconcile with approved contract).
