# Core AWS Workflow Mapping

## 1. Report submission

| Step | Component | Action / Data store | Access control |
|---|---|---|---|
| 1 | Browser | POST /submit over HTTP | Public port 80 |
| 2 | EC2 / Security Group | Forward traffic to FastAPI port 8000 | Allowed inbound rule |
| 3 | FastAPI | Validate form and optional JPEG/PNG, maximum 5 MiB | Application validation |
| 4 | PostgreSQL | Store report fields and hashed edit code | Internal Docker network |
| 5 | Amazon S3 | Store optional photo at reports/{id}/photo | LabRole, signed HTTPS request |
| 6 | FastAPI | Return report ID and one-time edit code | HTTP 201 |

PostgreSQL files persist on the encrypted EBS data volume.
Images are stored as S3 objects, not database binary fields.

## 2. Search and browse

1. Browser requests GET / with optional keyword, location,
   type and status filters.
2. FastAPI queries PostgreSQL through the internal Docker network.
3. PostgreSQL returns matching reports.
4. FastAPI renders the report grid using Jinja2 templates.
5. The default status filter is open.

The database is never exposed directly to the internet.

## 3. Photo retrieval

1. Browser requests GET /reports/{id}/photo.
2. FastAPI reads the photo key from PostgreSQL.
3. FastAPI retrieves the object from the private S3 bucket using
   temporary LabRole credentials.
4. FastAPI returns the image with its content type and
   Cache-Control: no-store.

The normal browser workflow does not expose S3 credentials.

An authorized POST /reports/{id}/temp-url request can alternatively
generate a presigned S3 URL using an edit or coordinator code.
Its configured lifetime is 60-900 seconds, with a default of 300.

## 4. Photo replacement

1. Browser sends POST /reports/{id}/photo with the edit code
   and replacement image.
2. FastAPI validates the image and authorizes the edit code.
3. The replacement is uploaded to the same S3 object key.
4. S3 versioning creates a new object version.
5. PostgreSQL stores the updated photo metadata.
6. Invalid edit codes return HTTP 403.

## 5. Claiming an item

1. Browser sends POST /reports/{id}/claim.
2. FastAPI checks the report edit code or coordinator code.
3. The authorized request updates the PostgreSQL status to claimed.
4. The item no longer appears in the default open report listing.
5. Unauthorized requests return HTTP 403.

The coordinator can close reports without knowing individual edit codes.

## 6. Disaster recovery

### EBS snapshot recovery

Encrypted EBS volume -> encrypted snapshot -> new encrypted volume
-> read-only inspection -> temporary PostgreSQL instance on a copy
-> recovered data verification.

### S3 logical database recovery

PostgreSQL -> pg_dump -> private S3 backups/ prefix
-> download with AWS CLI -> transactional psql restore
-> row count verification -> application health check.

The operator executes both recovery workflows.

## 7. Network and identity boundaries

- Public HTTP traffic is allowed on TCP 80.
- SSH is restricted to the administrator's IPv4 /32.
- PostgreSQL TCP 5432 is not published on the host.
- Application-to-database traffic stays within Docker's bridge network.
- EC2 uses LabInstanceProfile and temporary LabRole credentials.
- IMDSv2 is required with a hop limit of 2.
- S3 blocks anonymous public access and requires HTTPS.
- No NAT Gateway, Elastic IP or S3 Gateway Endpoint is deployed.
- Core browser traffic is HTTP; only synthetic data should be used.
