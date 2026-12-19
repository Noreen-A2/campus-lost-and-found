# AWS Credit Tracker

**Owner:** Maryam (Automation & Cost)  
**AWS account operator:** Noreen (single AWS Academy Learner Lab account)  
**Update cadence:** Weekly  
**Last tracker update:** 2026-12-19

## 1. Cost estimate baseline

These estimates are copied from [docs/cost/README.md](./README.md) and are planning estimates, not actual billed amounts.

| Scenario | Estimated cost (USD) | Basis |
|----------|---------------------:|-------|
| 50 active hours | $2.58 | Project estimate |
| 100 active hours | $3.35 | Project estimate |
| AWS Pricing Calculator baseline | $6.98 | Calculator baseline; includes 730 h public IPv4 and a baseline snapshot |

Calculator: https://calculator.aws/#/estimate?id=b2537db0ba8cf4979fcc6b16a7175e4ab31dc308

## 2. Weekly AWS Academy credit log

Noreen supplies the actual remaining-credit balance and usage from the single AWS Academy account. No balance or usage value is inferred here.

| Week ending (UTC) | Credits remaining (USD) | Hours used | Source / evidence | Updated by |
|-------------------|------------------------:|-----------:|-------------------|------------|
| 2026-12-19 (observation) | $49.90 | Not recorded | Learner Lab: $0.10 used of $50 | Noreen |

**Weekly update procedure**
1. Noreen provides the current AWS Academy credits remaining and hours used.
2. Maryam records the values above, the week-ending date, and the evidence/source.
3. Keep prior weekly rows as history; do not overwrite earlier weeks.

## 3. Elastic IP and NAT Gateway charge verification

The shared configuration specifies **no NAT Gateway and no Elastic IP** for the project architecture. This is a design constraint, not proof of zero billed usage.

| Item | Expected configuration | Actual billing verification |
|------|------------------------|-----------------------------|
| Elastic IP | None | 0 allocated addresses observed on 2026-12-19; billing not independently verified |
| NAT Gateway | None | 0 active gateways observed on 2026-12-19; billing not independently verified |

Only mark charges as **$0 confirmed** after the AWS account operator checks the account's resource state and billing data for the relevant period.

## 4. Final reconciliation

At project close, Noreen and Maryam should reconcile:
- Final AWS Academy credits remaining and total hours used.
- Actual project charges against the estimates above.
- Elastic IP and NAT Gateway usage/charges.
- Any differences, with the relevant billing period and evidence.

**Status:** Learner Lab budget and live resource checks recorded.
Budget usage is approximate and may be delayed. Final billing
reconciliation remains pending until project closure.
