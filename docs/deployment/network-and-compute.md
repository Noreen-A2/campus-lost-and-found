# Network and Compute Documentation

**Project:** Campus Lost and Found
**Owner:** Jana Mohamed Elghanam
**Scope:** Compute and Networking
**Authority:** CSE363 Full Project Plan v2, 16 December 2026.

## 1. AWS region and availability zone

- Region: `us-east-1`
- Availability Zone: `us-east-1a`

## 2. AWS VPC and subnets

- VPC: `10.0.0.0/16` (`clf-lab-vpc`).
- Public subnet: `10.0.1.0/24` in `us-east-1a`, auto-assign public IPv4 enabled, associated with a route table whose default route targets the Internet Gateway.
- Private subnet: `10.0.2.0/24` in `us-east-1a`, created as required by Plan v2, with no default route to an Internet Gateway or NAT Gateway. It is not used for the public EC2 application in the MVP.
- Internet Gateway attached to the VPC.
- No NAT Gateway and no Elastic IP. An S3 Gateway Endpoint is optional and requires team approval.

## 3. AWS security group

| Protocol | Port | Source | Rule |
|---|---:|---|---|
| HTTP | TCP 80 | `0.0.0.0/0` | Allowed |
| SSH | TCP 22 | Approved administrator IPv4 `/32` | Allowed |
| PostgreSQL | TCP 5432 | Internet | Blocked |
| App container | TCP 8000 | Internet | Blocked |

PostgreSQL remains on the internal Docker Compose network; it is not publicly exposed.

## 4. EC2 configuration

- Instance type: `t3.micro`.
- OS: Ubuntu Server 24.04 LTS (Canonical AMI resolved through the AWS public SSM parameter at launch).
- Availability Zone: `us-east-1a`.
- Root disk: encrypted 16 GiB `gp3`.
- Instance profile: `LabInstanceProfile` (role `LabRole`).
- IMDSv2 required; metadata hop limit `2`.
- No data disk is created by Jana's EC2 script; Nour owns the separate encrypted 5 GiB data disk and `/mnt/data` setup.

## 5. Naming and tags

AWS resources use the Plan v2 `clf-lab-<component>` naming convention and tags `Project=campus-lost-and-found`, `Course=CSE363`, `Environment=lab`, `Component`, `Author`, `Operator=noreen`, `ManagedBy`, and `Teardown=true`.

## 6. MCP networking handoff

The dedicated MCP security group permits TCP 443 from the Internet and TCP 22 only from the approved administrator `/32`. It must be applied/attached only during the approved MCP deployment sync. Jana prepares the SG helper and DuckDNS handoff; Maryam owns IP refresh, Ali owns Caddy, Noreen coordinates AWS changes, and Jowairya performs remote HTTPS tests. The DuckDNS token stays local in untracked `infra.env`.

## 7. Verification and evidence

The AWS read-only boundary/configuration checks verify VPC/subnet CIDRs, IGW attachment, public/private default-route policy, security-group ingress, EC2 type/AZ/IMDSv2/profile, and encrypted 16 GiB gp3 root disk. They do not prove public reachability. Noreen performs live AWS provisioning and captures redacted evidence; external HTTP and restricted SSH tests require approved client-side testing.

The Azure bonus network/VM runbook is in `scripts/azure/network/README.md`. The approved Azure Operator must confirm subscription, SKU restrictions, quota, region and cost before creating `rg-clf-bonus`; the scripts create a `10.0.0.0/16` VNet with `10.0.1.0/24` public and `10.0.2.0/24` private subnets, an NSG, and an Ubuntu 24.04 VM.

**Deployment status:** Documentation and scripts describe the target configuration; they do not claim that AWS/Azure resources have been deployed or externally tested.
