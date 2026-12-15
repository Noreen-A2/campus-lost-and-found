# docs/cost/ — Cost estimate and credit tracking

**Owner:** Maryam (Automation & Cost) · **Milestone:** M3–M4

## Baseline estimate (from the Milestone A proposal, rates checked 4 Dec 2026)
| Resource | Usage | USD / 30 days |
|----------|-------|---------------|
| EC2 t3.micro | 50 h × $0.0104 | 0.52 |
| EBS gp3 root + data | 21 GB × $0.08 | 1.68 |
| EBS snapshot | 2 GB × $0.05 | 0.10 |
| S3 Standard | 1 GB + 400 PUT + 2,000 GET | 0.03 |
| Public IPv4 | 50 h × $0.005 | 0.25 |
| **Total** | | **2.58** |

AWS Pricing Calculator: https://calculator.aws/#/estimate?id=b2537db0ba8cf4979fcc6b16a7175e4ab31dc308

## To maintain
- `credit-tracker.md`: date, lab (environment), remaining credit, hours used, notes. With seven separate labs, track each lab that holds project resources.
- Hidden charges: EBS volumes and snapshots bill while EC2 is stopped. No Elastic IP or NAT Gateway.
