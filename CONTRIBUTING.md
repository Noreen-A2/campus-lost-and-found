# Contributing to Campus Lost and Found

This guide applies to all seven team members. If something here is unclear, ask in the team chat or open an issue labelled `type:docs`.

## 1. Workflow overview

We use **GitHub Flow**: a single long-lived branch, `main`, and short-lived topic branches.

```
main ──●────────────●──────────────●───▶   (always deployable, protected)
        \          /              /
         feat/12-report-form     fix/31-upload-size-check
```

1. Every piece of work starts from a GitHub Issue. No issue, no branch.
2. Branch from the latest `main`.
3. Commit small, focused changes.
4. Open a pull request (PR) early; mark it **Draft** until it is ready.
5. Get review, address comments, squash-merge, delete the branch.

## 2. Branch naming

```
<type>/<issue-number>-<short-kebab-description>
```

| Type | Use for | Example |
|------|---------|---------|
| `feat` | New functionality | `feat/14-search-filters` |
| `fix` | Bug fix | `fix/27-photo-mime-check` |
| `infra` | AWS network, compute, IAM, storage definitions | `infra/8-vpc-and-subnets` |
| `docker` | Dockerfile, compose, image changes | `docker/16-compose-healthchecks` |
| `scripts` | Automation scripts | `scripts/19-restart-and-ip-check` |
| `test` | Tests and verification evidence | `test/22-t1-t8-results` |
| `docs` | Documentation only | `docs/5-architecture-diagram` |
| `chore` | Tooling, repo housekeeping | `chore/2-gitignore-update` |

Rules: lowercase, hyphens only, keep it under ~50 characters, always include the issue number.

## 3. Commit conventions

We follow [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/).

```
<type>(<scope>): <imperative summary, max 72 chars>

<optional body: what and why, wrapped at 72 chars>

Refs #<issue>   or   Closes #<issue>
```

**Types:** `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `infra`

**Scopes** (match the repository areas):

| Scope | Area |
|-------|------|
| `app` | FastAPI application |
| `db` | Schema, migrations, PostgreSQL config |
| `docker` | Dockerfile, `compose.yaml`, `.dockerignore` |
| `network` | VPC, subnets, routes, IGW, security groups |
| `compute` | EC2, user data, IMDSv2 |
| `iam` | LabRole, permission matrix |
| `ebs` | EBS volume, mount, snapshots |
| `s3` | Bucket configuration, lifecycle, policies |
| `scripts` | AWS CLI automation |
| `cost` | Pricing estimate, credit tracking |
| `tests` | Verification tests |
| `docs` | Documentation, report, diagrams |
| `repo` | Repository configuration |

**Examples**

```
feat(app): add lost/found report submission form
fix(app): reject uploads larger than 5 MB before reading body
infra(network): add public subnet and route table in us-east-1a
docker(compose): add db healthcheck and restart policy
docs(architecture): add EBS vs S3 trade-off with citations
```

Do **not** commit: secrets, `.env`, `*.pem`, AWS CLI config, generated files, large binaries, or real personal data. Every member's commits count toward the individual Git contribution log, so commit your own work from your own account.

## 4. Pull request guidelines

- **One issue per PR** where possible. Keep PRs small (aim for under ~400 changed lines).
- Title follows the commit format: `feat(app): add search filters`. The squash-merge commit uses this title.
- Fill in the PR template completely, including **how you tested** and **evidence** (screenshots, CLI output with account IDs and IPs redacted).
- Link the issue: `Closes #<n>`.
- **Reviews required:** at least **1 approval** from another member. Changes touching another member's area also need that area owner's approval (see `.github/CODEOWNERS`). Changes to `docs/integration/`, `docs/conventions/`, `.env.example` or `compose.yaml` need the Solution Architect's approval because they affect everyone.
- The author resolves all review comments before merging.
- Merge method: **Squash and merge**. Delete the branch after merging.
- Never force-push to `main`. Rebase your own branch on `main` if it falls behind.

### Reviewer checklist

- [ ] Does it do what the issue asks, and nothing unrelated?
- [ ] No secrets, account IDs, IPs, or personal data committed
- [ ] Follows naming conventions (AWS and Git)
- [ ] Shared contracts (`docs/integration/shared-configuration.md`) respected or updated
- [ ] Documentation updated where behaviour changed

## 5. Issue workflow

- Labels: `owner:<name>`, `area:<area>`, `type:<type>`, `priority:<level>`.
- Each issue lists **tasks, dependencies, deliverables, acceptance criteria**.
- If you are blocked by another issue, comment on it and mention the owner; add the `status:blocked` label.

## 6. Definition of done

An issue is done when:

1. All acceptance criteria are met and evidence is attached to the PR or issue.
2. The PR is reviewed and merged into `main`.
3. Related documentation (folder `README.md`, shared configuration, report notes) is updated.
4. Any AWS resources created only for testing are torn down or recorded in the cost tracker.
