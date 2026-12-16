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
