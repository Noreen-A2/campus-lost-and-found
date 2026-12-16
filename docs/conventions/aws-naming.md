# AWS resource naming and tagging convention

**Authority:** CSE363 Full Project Plan v2 (16 December 2026). **Owner:** Solution Architect (Noreen); review is required before live provisioning.

## 1. Plan v2 naming pattern

For the shared course lab, use the fixed prefix:

```text
clf-lab-<component>[-<qualifier>]
```

Examples: `clf-lab-vpc`, `clf-lab-subnet-public-use1a`, `clf-lab-igw`, `clf-lab-rtb-public`, `clf-lab-sg-web`, `clf-lab-ec2-app`, and `clf-lab-sg-mcp-https`.

Use lowercase letters, digits and hyphens only. Do not include secrets, student IDs or personal data in names. Do not substitute the superseded `shared` or `dev-jana` environment names for this Plan v2 lab unless Noreen approves a documented change.

## 2. Required tags

Apply these tags to every AWS resource that supports tags:

| Key | Value |
|---|---|
| `Name` | Resource name from the pattern above |
| `Project` | `campus-lost-and-found` |
| `Course` | `CSE363` |
| `Environment` | `lab` |
| `Component` | `network`, `compute`, `storage`, `iam`, `app`, etc. |
| `Author` | Responsible script author, e.g. `jana` |
| `Operator` | `noreen` for the single AWS account operator |
| `ManagedBy` | Script or console workflow name |
| `Teardown` | `true` |

Tags allow the team to inventory project resources and identify resources for approved teardown. Never run teardown based only on a tag query; confirm resource ownership and dependencies first.

## 3. Ownership boundary

Noreen owns and operates the single AWS Academy Learner Lab account. Jana authors the networking/compute scripts; this does not grant Jana permission to use or receive AWS credentials. Nour owns data-volume/storage work. Resource creation and changes happen only in the approved team sync and after Noreen reviews the shared configuration contract.
