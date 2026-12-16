# Network and Compute Documentation



**Project:** Campus Lost and Found  

**Owner:** Jana  

**Scope:** Compute and Networking



## 1. AWS Region and Availability Zone



- AWS Region: `us-east-1`

- Availability Zone: `us-east-1a`



## 2. VPC Configuration



- VPC CIDR: `10.20.0.0/16`

- DNS support and DNS hostnames are enabled.

- The VPC is used for the Campus Lost and Found application infrastructure.



## 3. Subnet Configuration



**Public Subnet**

- CIDR: `10.20.1.0/24`

- Availability Zone: `us-east-1a`

- Auto-assign public IPv4: Enabled



**Reserved Private Subnet**

- CIDR: `10.20.2.0/24`

- Reserved for future use.

- Not created in the MVP.



## 4. Internet Connectivity



- An Internet Gateway is attached to the VPC.

- The public subnet is associated with a public route table.

- The route table includes a default route (`0.0.0.0/0`) to the Internet Gateway.

- No NAT Gateway or Elastic IP is used in the MVP.



## 5. Security Group Rules



| Protocol | Port | Source | Rule |

|---|---:|---|---|

| HTTP | 80 | `0.0.0.0/0` | Allowed |

| SSH | 22 | Team public IP `/32` | Allowed |

| PostgreSQL | 5432 | Internet | Blocked |



PostgreSQL is not exposed publicly. The application communicates with the database through the internal Docker Compose network.



## 6. EC2 Configuration



- Instance type: `t3.micro`

- Operating System: Ubuntu Server 24.04 LTS

- AMI: Latest Canonical Ubuntu 24.04 AMI retrieved through the AWS public SSM parameter.

- Root volume: 16 GB gp3, encrypted.

- Data volume: 5 GB gp3, encrypted.

- Instance profile: `LabInstanceProfile`

- IMDSv2: Required

- Metadata hop limit: 2



## 7. Data Volume Setup



The additional EBS data volume is prepared using `setup-data-volume.sh`.



- Mount point: `/mnt/data`

- Filesystem: ext4

- Persistent mounting: Configured using the volume UUID in `/etc/fstab`.

- Mount option: `nofail`

- PostgreSQL data directory: `/mnt/data/postgres`



The correct data device must be identified on the EC2 instance before running the setup script.



## 8. Network Boundary Verification (T6)



The network boundary test verifies that allowed traffic can reach the application while restricted traffic remains blocked.



| Test | Expected Result |

|---|---|

| Access application through HTTP port 80 | Allowed |

| SSH access from the approved team IP `/32` | Allowed |

| Access PostgreSQL through public port 5432 | Blocked |

| Access PostgreSQL through the internal Compose network | Allowed |



**Evidence to collect after deployment:**

- Security Group inbound rules.

- Successful application access through the public URL.

- Verification that PostgreSQL is not publicly accessible.



**Test Owner:** Jana



## 9. Integration Handoff



The following information should be shared with the integration team after the infrastructure is created:



- VPC ID

- Public Subnet ID

- Internet Gateway ID

- Route Table ID

- Security Group ID

- EC2 Instance ID

- Public IP address or public URL



**Important:** AWS resources are created and operated by the Solution Architect. This document describes the configuration and verification requirements; it does not mean the resources have already been deployed or tested.

