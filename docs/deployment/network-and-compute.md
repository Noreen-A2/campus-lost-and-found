# Network and Compute
**Project:** Campus Lost and Found  
**Owner:** Jana — Compute & Networking  
**Plan:** CSE363 Full Project Plan v2, 16 December 2026.
## AWS
Region/AZ `us-east-1/us-east-1a`. VPC `10.0.0.0/16`; public subnet `10.0.1.0/24` routes default traffic through the IGW; private subnet `10.0.2.0/24` has no default route. No NAT Gateway or Elastic IP.
EC2: Ubuntu Server 24.04 LTS, `t3.micro`, encrypted 16 GiB gp3 root, `LabInstanceProfile`, IMDSv2 required with hop limit 2.
Web security group: TCP 80 from Internet; TCP 22 from `ADMIN_CIDR` /32 only. No public PostgreSQL 5432 or app 8000.
AWS resources use naming convention `clf-lab-<component>` and required tags `Name`, `Project=campus-lost-and-found`, `Course=CSE363`, `Environment=lab`, `Component`, `Author=jana111444`, `Operator=noreen`, `ManagedBy=script:<script-name>.sh`, `Teardown=true`.
## MCP HTTPS (#33)
During HTTPS phase the MCP EC2 instance has only the dedicated MCP security group attached. Its inbound rules are TCP 443 from Internet and TCP 22 from `ADMIN_CIDR` /32. The web security group is detached, so port 80 is not open on that instance. Ali owns Caddy; Maryam owns DuckDNS refresh; Noreen coordinates AWS changes.
## Azure bonus
Scripts use `AZ_*` names from `infra.env.example`. VNet `10.0.0.0/16`, public `10.0.1.0/24`, private `10.0.2.0/24`; NSG HTTP/HTTPS and admin-only SSH; Ubuntu 24.04 VM. Azure resources carry `project=campus-lost-and-found`, `course=CSE363`, `environment=bonus`, `owner=azure-operator`, `teardown=true`.
## Verification and status
AWS `boundary-tests.sh` checks CIDRs, route policy, SG ingress, EC2 profile/metadata and encrypted root disk. Azure `04-verify.sh` checks control-plane state. These checks do not establish public reachability. AWS/Azure live deployment and external tests are not claimed here. Nour owns the separate data-volume script and related storage work.
