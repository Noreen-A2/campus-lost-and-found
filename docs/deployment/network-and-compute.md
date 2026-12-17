# Network and Compute
**Project:** Campus Lost and Found  
**Owner:** Jana — Compute & Networking  
**Plan:** CSE363 Full Project Plan v2, 16 December 2026.
## AWS
Region/AZ `us-east-1/us-east-1a`. VPC `10.0.0.0/16`; public subnet `10.0.1.0/24` routes default traffic through the IGW; private subnet `10.0.2.0/24` has no default route. No NAT Gateway or Elastic IP.
EC2: Ubuntu Server 24.04 LTS, `t3.micro`, encrypted 16 GiB gp3 root, `LabInstanceProfile`, IMDSv2 required with hop limit 2.
Web security group: TCP 80 from Internet; TCP 22 from `ADMIN_CIDR` /32 only. No public PostgreSQL 5432 or app 8000.
AWS resources use naming convention `clf-lab-<component>` and required tags `Name`, `Project=campus-lost-and-found`, `Course=CSE363`, `Environment=lab`, `Component`, `Author=jana111444`, `Operator=noreen`, `ManagedBy=script:<script-name>.sh`, `Teardown=true`.
## Verification and status
AWS `boundary-tests.sh` runs live reachability probes from the administrator workstation and a separately verified non-admin host: it checks HTTP/80 and administrator SSH/22 access, confirms external PostgreSQL/5432 and unlisted TCP/2222 are blocked, verifies SSH/22 is blocked from the non-admin host, and checks that the EC2 host has no listening TCP/5432 socket. These are live probes and require the configured instance, credentials, and probe host; they are not merely CIDR or route inspections. AWS live deployment and external test execution are not claimed here. Nour owns the separate data-volume script and related storage work.
