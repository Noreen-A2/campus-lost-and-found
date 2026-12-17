# LabRole Permission Matrix

**Owner:** Nour  
**Branch:** `infra/storage-iam`  
**AWS Region:** `us-east-1`  
**IAM Role:** `LabRole`

## 1. Purpose

This document identifies the AWS permissions required by the Campus Lost and Found project and compares them with the permissions available through the AWS Academy Learner Lab `LabRole`.

The goal is to follow the principle of least privilege and verify that the application can access the required resources without using static AWS credentials.

**Important:** Actual permission results must be verified by Noreen in the shared AWS Learner Lab account. No permission is marked as confirmed without execution evidence.

## 2. EC2 Permissions

| AWS Action | Purpose | Expected Result | Evidence |
|---|---|---|---|
| `ec2:DescribeInstances` | Check EC2 instance details | To be verified | AWS CLI output |
| `ec2:DescribeIamInstanceProfileAssociations` | Verify attached instance profile | To be verified | AWS CLI output |

## 3. EBS Permissions

| AWS Action | Purpose | Expected Result | Evidence |
|---|---|---|---|
| `ec2:DescribeVolumes` | View EBS volumes | To be verified | AWS CLI output |
| `ec2:CreateVolume` | Create the project data volume | To be verified | AWS CLI output |
| `ec2:AttachVolume` | Attach the data volume to EC2 | To be verified | AWS CLI output |
| `ec2:CreateSnapshot` | Back up the data volume | To be verified | AWS CLI output |
| `ec2:DescribeSnapshots` | View available snapshots | To be verified | AWS CLI output |

## 4. S3 Permissions

| AWS Action | Purpose | Expected Result | Evidence |
|---|---|---|---|
| `s3:ListBucket` | List objects in the project bucket | To be verified | AWS CLI output |
| `s3:GetObject` | Retrieve uploaded photos | To be verified | AWS CLI output |
| `s3:PutObject` | Upload photos | To be verified | AWS CLI output |
| `s3:DeleteObject` | Delete an object when required | To be verified | AWS CLI output |
| `s3:GetBucketVersioning` | Check bucket versioning | To be verified | AWS CLI output |

## 5. Restricted IAM Actions

| AWS Action | Purpose | Expected Result | Evidence |
|---|---|---|---|
| `iam:CreateUser` | Attempt to create an IAM user | Expected Denied | `test-denied-iam.sh` output |
| `iam:CreateAccessKey` | Create a permanent access key | Expected Denied | AWS CLI output |

These operations are not required by the application and should remain restricted.

## 6. Least-Privilege Requirements

The application should:

- Use the EC2 instance profile `LabInstanceProfile`.
- Access AWS services through temporary credentials provided by the instance role.
- Avoid hardcoded AWS access keys and secret keys.
- Access only the project S3 bucket.
- Receive only the permissions required for its operations.

## 7. Verification Status

All permissions remain pending verification until Noreen executes the relevant checks in the shared AWS Learner Lab environment.

Actual results and redacted evidence will be added after execution.

**Verification owner:** Noreen (AWS Operator)  
**Documentation owner:** Nour (Identity & Storage)

## 8. Application calls mapped to IAM actions

The FastAPI app (`app/storage.py`, `S3Storage`, on `feat/application`) and the ops scripts need these S3 actions. This is why `least-privilege-policy.json` grants what it grants, and nothing more.

| Caller | Code or script | S3 API call | IAM action | Resource |
|---|---|---|---|---|
| App: submit / replace photo | `S3Storage.upload_photo` | `PutObject` on `reports/{id}/photo` | `s3:PutObject` | `.../reports/*` |
| App: show photo (proxied) | `S3Storage.get_photo` | `GetObject` | `s3:GetObject` | `.../reports/*` |
| App: presigned URL helper | `S3Storage.generate_temp_url` | presigned `GetObject` (signed locally, no API call) | `s3:GetObject` when used | `.../reports/*` |
| Ops: database dump | `db-backup-to-s3.sh` (Maryam) | `PutObject` on `backups/db-<ts>.sql` | `s3:PutObject` | `.../backups/*` |
| Ops: database restore | `db-restore-from-s3.sh` (Maryam) | `ListBucket` (prefix `backups/`), `GetObject` | `s3:ListBucket`, `s3:GetObject` | bucket, `.../backups/*` |

Open question for Nour: `least-privilege-policy.json` also grants `s3:DeleteObject`, but no current app code or ops script deletes objects. Keep it only if a delete feature is planned; otherwise removing it makes the policy tighter.

Not granted to the app on purpose: bucket configuration (`s3:PutBucket*`), version deletion (`s3:DeleteObjectVersion`) and any IAM, EC2 or EBS action. Those belong to the operator (Noreen) and the teardown script, not the running application.

## 9. How each row is verified

| Check | Script (run by Noreen) | Where it runs | Expected result |
|---|---|---|---|
| Instance profile attached | `scripts/aws/storage/check-instance-profile.sh` | Operator machine | `PASS: The expected IAM Instance Profile is attached.` |
| App reaches S3 with zero static keys | `scripts/aws/storage/test-labrole-s3-access.sh <bucket> --container` | On the EC2 instance | No static keys, IMDSv1 → 401, caller is `assumed-role/LabRole/...`, put/get OK, container check OK |
| `iam:CreateUser` denied | `scripts/aws/storage/test-denied-iam.sh` | Operator machine | `PASS: iam:CreateUser was denied as expected.` + redacted `AccessDenied` |
| EBS create, attach, snapshot | `create-ebs-volume.sh`, `create-ebs-snapshot.sh`, `restore-ebs-snapshot.sh` | Operator machine | Volume and snapshot `Encrypted: true`; restore result or exact block error recorded |
| S3 bucket actions | `create-s3-bucket.sh`, `test-s3-versioning.sh`, `test-presigned-url.sh`, `test-s3-security.sh` | Operator machine | All `PASS` lines |
| S3 test cleanup | `cleanup-s3-test-objects.sh` (after evidence is saved) | Operator machine | Nothing left under `reports/test/` |

When a row is verified, replace `To be verified` in sections 2–5 with `Allowed` or `Denied` and link the redacted log in `docs/evidence/aws/` (for example `docs/evidence/aws/7-denied-iam-20261220.txt`).
