# Verification test plan (T1–T8)

**Owner:** Jowairya. Test definitions are to be finalised with the team in M0/M4. The rows below are a starting proposal derived from the Milestone A proposal; adjust IDs to match the course rubric.

| ID | Test | Expected result | Evidence from |
|----|------|-----------------|---------------|
| T1 | Submit a lost/found report with a valid JPEG/PNG photo | Report ID and edit code returned; row in PostgreSQL; object in S3 | Hana |
| T2 | Upload rejected for wrong type or > 5 MB | HTTP 400/413, nothing stored | Hana |
| T3 | Search by keyword, location, type | Only matching open reports shown | Hana |
| T4 | Replace photo with edit code; mark as claimed | New S3 version of the same key; status `claimed` | Hana, Nour |
| T5 | Data persistence: recreate containers / reboot EC2 | Reports still present (EBS bind mount) | Ali, Nour |
| T6 | Network boundary: port 80 reachable, 5432 and others blocked | Allowed vs blocked results | Jana |
| T7 | IAM: LabRole S3 access works without keys; `aws iam create-user` denied | AccessDenied captured | Nour |
| T8 | Backup and restore: EBS snapshot + `pg_dump` in S3, restore succeeds | Restored data matches | Nour, Maryam |
| R1 | Container-failure recovery | Killed container restarts and becomes healthy | Ali, Jowairya |
