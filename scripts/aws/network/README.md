# AWS networking & compute — Jana (#4, #5, #6)

Target follows CSE363 Full Project Plan v2: region us-east-1, AZ us-east-1a, VPC 10.0.0.0/16, public subnet 10.0.1.0/24, private subnet 10.0.2.0/24; Ubuntu 24.04 t3.micro, encrypted 16 GiB gp3 root, IMDSv2 required (hop limit 2), LabInstanceProfile.

The web security group allows TCP 80 publicly and TCP 22 from ADMIN_CIDR (/32) only. There is no inbound 5432 or 8000 rule. No NAT Gateway or Elastic IP is created; the private subnet has no default route.

## Run order (AWS operator: Noreen only)

1. Copy root infra.env.example to untracked infra.env. Set ADMIN_CIDR to the operator's current public IPv4 /32 and set KEY_NAME to an existing EC2 key pair. Never commit infra.env or credentials.
2. Run create-vpc.sh and save VPC_ID.
3. Run create-subnets.sh and save PUBLIC_SUBNET_ID and PRIVATE_SUBNET_ID.
4. Run create-igw.sh and save IGW_ID.
5. Run configure-routes.sh.
6. Run create-security-groups.sh and save SG_ID.
7. Run create-ec2.sh and save INSTANCE_ID and PUBLIC_IP.
8. On a newly launched instance, wait for cloud-init: ssh -i "$SSH_KEY_PATH" ubuntu@PUBLIC_IP 'cloud-init status --wait && docker compose version'. The first login after Docker installation may need a fresh session for the ubuntu docker-group membership.
9. Verify IMDSv2 from the instance: an unauthenticated GET to http://169.254.169.254/latest/meta-data/ must return HTTP 401; obtain a token with a PUT to /latest/api/token using X-aws-ec2-metadata-token-ttl-seconds: 21600, then repeat the metadata GET with X-aws-ec2-metadata-token: TOKEN and confirm it succeeds. Never place the token in evidence.
10. Configure the application stack using Ali's Compose deliverable, then run boundary-tests.sh with the required probe settings below.

The scripts are parameterized from infra.env, use the AWS CLI, and validate key resource attributes before reuse. They do not create live resources unless Noreen runs them in the approved Learner Lab.

## Boundary test prerequisites

boundary-tests.sh performs two allowed external probes (HTTP 80 and administrator SSH 22) and three blocked probes (external TCP 5432, unlisted TCP 2222, and SSH 22 from a separate non-admin host). It also checks the EC2 host's listening sockets for TCP 5432.

Set these local, untracked infra.env values before running it:

- SSH_KEY_PATH: path to the administrator EC2 private key.
- NON_ADMIN_PROBE_HOST and NON_ADMIN_PROBE_USER: a separate Linux host reachable by SSH.
- NON_ADMIN_PROBE_CIDR: that host's actual public IPv4 /32, different from ADMIN_CIDR.
- NON_ADMIN_PROBE_KEY_PATH: optional separate SSH private-key path; defaults to SSH_KEY_PATH.

The non-admin host must have nc installed. If it cannot be reached or does not have nc, the script reports a failure rather than treating a connection/setup error as proof that SSH is blocked. The workstation running the script must have aws, curl, nc and ssh installed. Capture the full PASS/FAIL output as redacted evidence.

## MCP HTTPS (#33)

update-sg-mcp-https.sh reconciles a dedicated MCP security group to TCP 443 public and TCP 22 from ADMIN_CIDR, then attaches only this SG to INSTANCE_ID. This removes the web SG and port 80 from that instance. Run only during the agreed MCP deployment window with Noreen; it changes the instance's attached security groups. Ali owns Caddy and Maryam owns DuckDNS IP refresh. This script does not register the DuckDNS name or deploy Caddy.

Before the HTTPS phase, register the free DuckDNS subdomain in the operator's DuckDNS account and place the domain/token only in local untracked infra.env. Never commit the token or include it in evidence.

## Ownership boundary

Nour owns data-volume creation, filesystem setup, mounting, snapshots and restore. This branch does not modify Nour's scripts/setup-data-volume.sh.
