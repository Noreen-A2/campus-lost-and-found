# AWS vs Azure — comparative report draft (CSE363)

**Contributors:** Jana Mohamed Elghanam (compute, networking/security, deployment) and Nour Ahmed Rashad (storage, identity/access).  
**Final editor:** Noreen Osama Youssry Abdelwahab.  
**Status:** Working draft. This document separates implemented design/scripts from live observations. No cloud result is described as observed until the operator records evidence.

## 1. Executive summary

This project compares an AWS-based Campus Lost and Found deployment with an independent Azure bonus deployment. The AWS environment is executed in the team's single AWS Academy Learner Lab account by Noreen. The Azure bonus is intended to run in one Resource Group under the approved Azure Operator. Both designs use Linux virtual machines, segmented virtual networks, restricted administrative access and a Dockerized FastAPI application.

At the time of this draft, the repository contains infrastructure scripts and configuration/runbook material. The scripts have not, by themselves, proved live resource creation, browser reachability, actual deployment time, cost, quota availability or recovery. Those results must be added from the AWS/Azure execution evidence before the report is finalized.

## 2. Compute and virtualization — Jana

### AWS design

The core AWS design uses an Ubuntu Server 24.04 EC2 instance of type `t3.micro` in `us-east-1a`. The root disk is configured as an encrypted 16 GiB gp3 volume. Instance metadata requires IMDSv2 and uses hop limit 2. The instance profile is `LabInstanceProfile`, avoiding static AWS access keys on the VM.

The `create-ec2.sh` script resolves the current Ubuntu 24.04 AMI through the public Canonical SSM parameter, launches the instance in the public subnet, applies project tags, and validates instance type, subnet, Availability Zone, metadata settings, profile and root volume. On a new instance, cloud-init installs Docker Engine and the Docker Compose plugin. Noreen must run the script in the Learner Lab and verify cloud-init completion and `docker compose version`.

### Azure design

The Azure bonus uses an Ubuntu Server 24.04 virtual machine in `rg-clf-bonus`. The initial candidate size is `Standard_B1s`, a burstable low-cost starting point for a small demonstration, subject to the subscription's actual restrictions, quota and credit coverage. The operator must run `01-check-vm-skus.sh` in the selected region and confirm that the SKU is permitted and affordable before provisioning. The region is deliberately not hard-coded: it must be selected from enabled regions that offer the chosen SKU and sufficient quota.

The Azure scripts use `az vm create` with the Ubuntu 24.04 image alias, selected VM size, SSH public-key authentication, a Standard public IP and a managed OS disk. The application owner must then deploy the existing Docker Compose application and verify the browser URL and `/health`.

### Compute comparison

| Dimension | AWS | Azure |
|---|---|---|
| VM service | EC2 | Azure Virtual Machines |
| Proposed OS | Ubuntu Server 24.04 | Ubuntu Server 24.04 |
| Initial size | `t3.micro` | `Standard_B1s` candidate |
| Root/OS disk | 16 GiB encrypted gp3 | 30 GiB Standard_LRS OS disk in current script |
| Identity for cloud operations | `LabInstanceProfile` | SSH public-key login; cloud RBAC is managed separately |
| Availability decision | Fixed project region/AZ in the plan | Operator chooses a permitted region after SKU/quota/cost checks |

**Evidence to add after execution:** actual instance/VM IDs, image version, selected Azure SKU and region, boot completion, Docker/Compose versions, memory usage and browser health check. Do not infer these from successful script submission.

## 3. Networking and security — Jana

### AWS network

The AWS plan defines VPC `10.0.0.0/16`, public subnet `10.0.1.0/24`, and private subnet `10.0.2.0/24` in `us-east-1a`. The public route table sends the default route to an Internet Gateway. The private subnet has no default Internet Gateway route. No NAT Gateway or Elastic IP is part of the design, avoiding unnecessary recurring charges.

The web security group allows TCP 80 from the Internet and TCP 22 only from the administrator's IPv4 `/32`. It does not allow inbound TCP 5432 or application-internal ports. The EC2 instance is launched in the public subnet. PostgreSQL remains on the internal Docker network and is not published to the host.

### Azure network

The Azure design uses VNet `10.0.0.0/16`, public subnet `10.0.1.0/24`, and private subnet `10.0.2.0/24`. The current demo VM is placed in the public subnet. The NSG permits HTTP 80 and HTTPS 443 from Internet clients and restricts SSH 22 to the Azure operator's IPv4 `/32`. The private subnet is reserved for internal resources and is not used by the single-VM demo.

### AWS-to-Azure network mapping

| AWS | Azure | Practical role |
|---|---|---|
| VPC | Virtual Network (VNet) | Network address boundary |
| Subnet | Subnet | Public/private segmentation |
| Internet Gateway | Internet connectivity through Azure virtual network/public IP model | Public access path |
| Security Group | Network Security Group (NSG) | Stateful traffic filtering |
| EC2 | Azure Virtual Machine | Application compute host |

AWS Security Groups are associated with network interfaces/instances, while Azure NSGs can be associated with subnets and/or network interfaces. The Azure implementation attaches the web NSG to the public subnet and also selects it during VM creation; effective NIC/subnet rules must be inspected after provisioning. Both platforms support stateful filtering, but their rule priorities, default rules and attachment scopes differ.

### Security verification

The AWS boundary script checks VPC/subnet CIDRs, public/private routing, web security-group rules, instance metadata settings and root-volume encryption. It also performs external connectivity probes: HTTP and administrator SSH should succeed; PostgreSQL 5432, an unlisted port and SSH from a separate non-admin probe host should fail. The script checks host listening sockets to confirm 5432 is not published.

The Azure verification script asserts the VM is running with a public IP, expected size and region, both VNet subnet CIDRs, the expected NSG association, and HTTP/HTTPS plus administrator-only SSH rules. The operator must still test the deployed application from a browser.

**Evidence to add after execution:** redacted AWS CLI outputs and probe results; Azure CLI outputs and NSG rule listing; browser screenshot; no secrets or tokens in evidence.

## 4. Ease of deployment and administration — Jana

The AWS workflow is repeatable and divided into small Bash scripts: VPC, subnets, Internet Gateway, routes, security groups and EC2. The operator supplies IDs through the untracked `infra.env` file and runs the scripts in the documented order. This provides clear checkpoints and makes the AWS setup reproducible, but it requires the account owner (Noreen) to execute live steps and provide resource IDs/evidence. The Learner Lab's four-hour session limit and changing public IP require the operator to refresh the admin `/32` before SSH tests.

The Azure workflow is also script-driven, but depends on the student's Azure subscription, allowed regions, VM SKU restrictions, vCPU quota and credit coverage. The SKU-check script is therefore a required preflight step. The Resource Group provides a single lifecycle boundary for the bonus resources. Azure execution is not complete until the VM runs the Dockerized application and browser access plus `/health` are verified.

For both clouds, a successful CLI command is not sufficient evidence that the application is usable. The final report should compare actual provisioning time, troubleshooting steps, cost/credit observations and teardown only after the operator records them.

## 5. Storage and persistence — Nour contribution pending

**Owner: Nour.** Add the hands-on comparison of AWS encrypted EBS data volume, snapshots, S3 bucket controls/versioning and presigned URLs against Azure Managed Disk, disk snapshots, private Blob container and SAS access. Include recovery observations only after the respective restore procedures have been executed and evidenced.

## 6. Identity and access management — Nour contribution pending

**Owner: Nour.** Add the AWS LabRole/least-privilege policy and denied-IAM observations, then compare them with Azure RBAC role scope and the actual role assignment used. Distinguish AWS IAM identities/policies from Azure subscription/resource-group/resource-level RBAC.

## 7. Pricing and resource management — Maryam notes pending

**Owner: Maryam.** Add the approved AWS Pricing Calculator estimate, actual Learner Lab credit observations, Azure pricing estimate/credits, and the explained CLI operations across at least two Azure services. Do not treat estimates as actual charges. Confirm zero NAT Gateway and Elastic IP usage in AWS and include teardown evidence.

## 8. Conclusions and final evidence gate

The two designs provide equivalent high-level capabilities but use different service names, identity models and network-rule attachment scopes. AWS is constrained by the single shared Learner Lab operator model; Azure is constrained by the student's subscription, quota and region/SKU availability. The final conclusion about ease, performance and cost must be based on the team's recorded deployments rather than assumptions.

Before final submission, complete the Nour and Maryam sections, add measured AWS/Azure observations, attach the architecture diagram and evidence screenshots, record final resource teardown, and have Noreen perform the final edit.
