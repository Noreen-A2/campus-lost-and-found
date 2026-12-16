# AWS vs Azure — Compute and Networking (draft)
## AWS
The AWS design uses one VPC in `us-east-1` with public and private subnets. The public subnet has an Internet Gateway default route; the private subnet intentionally has no default route. This avoids NAT Gateway cost. The web security group allows HTTP and restricts SSH to the administrator IPv4 /32. The EC2 target is Ubuntu 24.04 on `t3.micro`, with an encrypted 16 GiB gp3 root volume, IMDSv2 required and the course instance profile.
## Azure
The Azure bonus design uses a Resource Group, VNet with public/private subnets, NSG, and Ubuntu 24.04 VM. HTTP/HTTPS are allowed for the web endpoint; SSH is restricted to the Azure operator IPv4 /32. VM size and region must be selected after checking SKU restrictions, subscription quota and cost.
## Comparison (based on intended scripts, not live deployment)
AWS scripts are written for the team's single AWS Academy Learner Lab and require Noreen to execute provisioning. Azure scripts require a valid Azure subscription and operator approval; availability and cost must be confirmed before deployment. Both designs separate public and private subnets and restrict administrative SSH. Actual deployment time, costs, availability and external connectivity should be added only after hands-on execution and evidence are collected.
