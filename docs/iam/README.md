# docs/iam/

**Owner:** Nour · **Branch:** `infra/storage-iam`

- `labrole-permission-matrix.md`: actions the project needs (EC2, EBS, S3) vs what LabRole allows, with evidence links.
- `least-privilege-policy.json`: the narrower production policy scoped to the single bucket (documentation only; cannot be created in Learner Lab).
- Denied-action proof (`scripts/aws/storage/test-denied-iam.sh` output) referenced from `docs/evidence/aws/`.
- Azure bonus: RBAC notes (e.g. Storage Blob Data Contributor scoped to the storage account/container) and AWS IAM vs Azure RBAC comparison notes.
