# AWS vs Azure — Jana's draft contribution (Issue #44)

> Draft framework only. Replace bracketed observations with results from the team's actual AWS/Azure runs. Do not claim a resource was deployed or tested until the operator has captured evidence.

## Compute

The AWS design uses an Ubuntu 24.04 LTS EC2 `t3.micro` instance in `us-east-1a`, with an encrypted 16 GiB gp3 root volume. The Azure comparison uses an Ubuntu 24.04 LTS Linux VM. The proposed starting size is `Standard_B1s`, subject to `az vm list-skus`, regional availability, and Azure for Students quota.

**Observed result:** [Record actual Azure VM size, region, successful/failed SKU check, and any quota restriction.]

**Comparison:** AWS instance selection is expressed through EC2 instance families and sizes; Azure uses VM sizes such as B-series. In both clouds, the smallest eligible burstable size is suitable for a low-traffic demonstration only after checking CPU/RAM limits and application workload.

## Networking and security

The AWS network uses VPC `10.0.0.0/16`, public subnet `10.0.1.0/24`, and private subnet `10.0.2.0/24`. The public subnet routes through an Internet Gateway; the private subnet has no internet default route. The web security group allows TCP 80 publicly and TCP 22 only from the administrator's IPv4 `/32`. Database port 5432 and application port 8000 are not exposed. No NAT Gateway or Elastic IP is provisioned.

The Azure design maps these concepts to VNet `10.0.0.0/16`, public/private subnets, and a Network Security Group. The NSG permits only required web traffic (TCP 80/443) and SSH from the Azure operator's `/32`. The private subnet is created without a public VM attachment.

**Observed result:** [Record actual VNet/subnet/NSG creation, inbound rule review, and any differences imposed by the subscription.]

**Comparison:** AWS VPC and Azure VNet both provide isolated virtual network address spaces and subnets. AWS Security Groups are stateful controls attached to network interfaces/instances; Azure NSGs apply inbound/outbound rules at subnet or NIC scope. In either cloud, admin access should be restricted to a known `/32`, and database/application internals should remain private.

## Ease of deployment

The AWS workflow uses AWS CLI scripts and a shared `infra.env` configuration file. The Azure workflow uses Azure CLI scripts and the same parameterized approach. Both benefit from explicit prerequisites, repeatable naming, least-privilege access, and verification commands.

**Observed result:** [Compare setup time, login/subscription steps, permission or quota errors, command clarity, and verification output based on the team's real run.]

## Evidence to attach

- AWS: redacted output for VPC, subnets, IGW/routes, security group, EC2 instance, and boundary tests (captured by Noreen).
- Azure: SKU availability output, VNet/subnets, NSG rules, VM details and browser access screenshot (captured by the approved Azure Operator).
- Cost notes: actual region/SKU and pricing estimate; distinguish estimates from billed usage.

## References to project configuration

- AWS scripts: `scripts/aws/network/`
- Azure scripts: `scripts/azure/network/`
- Azure bonus requirements: Project Plan v2, Section 7
