# Full project update — CSE363 Plan v2 (16 Dec 2026)

This package is the full project working tree based on the supplied repository snapshot, with Jana’s networking/compute deliverables overlaid from the Plan v2 update. It is intended to be merged into the existing Git checkout; it does not contain `.git` history.

## Jana deliverables included
- AWS networking/EC2 scripts under `scripts/aws/network/`
- Azure network/VM scripts under `scripts/azure/network/`
- MCP HTTPS security-group helper and DuckDNS handoff
- `infra.env.example` and Jana’s AWS-vs-Azure report draft
- Updated script/runbook documentation, review results and completion status

## Preserved
- Nour’s `scripts/setup-data-volume.sh` is copied unchanged from the supplied repository snapshot.
- Existing application, storage, IAM, Docker, tests, and team documentation files are retained.
- No `.git` directory is included; use the existing local Git checkout so branch and commit history remain intact.

## Validation and limits
- Bash syntax checks (`bash -n`) were run on all shell scripts included in Jana’s update.
- This does not represent live AWS/Azure deployment or connectivity evidence. AWS live execution belongs to Noreen; Azure execution requires an eligible subscription/operator.
- Do not commit local `infra.env`, credentials, tokens, private keys, connection strings, or API keys.
