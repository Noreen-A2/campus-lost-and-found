# iam/ — Identity and access

**Owner:** Nour (Identity & Storage) · **Milestone:** M1

## Deliverables
- `permission-matrix.md`: actions the project needs (EC2, EBS, S3) vs what `LabRole` allows, with evidence.
- `denied-action-test.md`: proof that a blocked action fails (`aws iam create-user ...` returns AccessDenied), with redacted output.
- `least-privilege-policy.json`: the narrower policy the app role **would** use outside the lab (bucket-scoped `s3:GetObject`, `s3:PutObject`, `s3:ListBucket`, etc.). Documentation only; it cannot be created in Learner Lab.
