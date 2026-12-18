# Campus Lost and Found deployment guide

CSE363 · Docker and Deployment · Ali Hassan Hezema (23101422)

## Scope

The local FastAPI prototype exposes /, /health and /db-test. It does not upload photos or implement the final report workflows. Local startup and automatic recovery were observed on Docker Desktop. The AWS procedure below is a handoff for Noreen and remains unverified on EC2. Use synthetic records only.

## 1. Start locally

Open PowerShell in cloud-pr with Docker Desktop running in Linux container mode. Use Compose v2 or later. Python runs inside the image.

```powershell
docker version
docker compose version
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

For a new installation, set POSTGRES_PASSWORD in .env to a unique random value of at least 32 alphanumeric characters. The prototype inserts it directly into a URL. Keep POSTGRES_DB=campus_db, POSTGRES_USER=campus_user and POSTGRES_DATA_PATH=./local-data/postgres. Preserve credentials for an existing database. Editing .env does not reset an initialized PostgreSQL password. Keep .env and local-data private. Avoid syncing live PostgreSQL files with OneDrive. For a new setup choose an unsynced directory, and back up existing data before changing its path.

```powershell
docker compose config --quiet
docker compose up -d --build --wait
docker compose ps
Invoke-RestMethod http://127.0.0.1:8000/health
Invoke-RestMethod http://127.0.0.1:8000/db-test
docker compose exec app id
docker stats --no-stream
```

Expect both services healthy, status healthy, database Connected with result 1, and UID 10001. The health route checks HTTP availability only. The database route performs SELECT 1. The app connects to db:5432 on the backend bridge. PostgreSQL has no host port. Each service has a 0.75 CPU limit, with 256 MiB for the app and 384 MiB for PostgreSQL.

## 2. Verify local persistence and recovery

Use the test stack when a short interruption is acceptable. Record the same row before and after recreation.

```powershell
docker compose exec db psql -U campus_user -d campus_db -c "CREATE TABLE IF NOT EXISTS persistence_test (id SERIAL PRIMARY KEY, name VARCHAR(100)); INSERT INTO persistence_test(name) VALUES ('demo-record') RETURNING *;"
docker compose down
docker compose up -d --wait
docker compose exec db psql -U campus_user -d campus_db -c "SELECT * FROM persistence_test ORDER BY id DESC LIMIT 1;"
```

The bind mount keeps database files outside the container. Local persistence alone does not verify EBS. For the restart test, wait until the service has been running for at least 10 seconds.

```powershell
docker inspect (docker compose ps -q app) --format '{{.RestartCount}}'
docker compose exec -T app python -c "import os,signal; os.kill(1,signal.SIGTERM)"
Start-Sleep -Seconds 20
docker inspect (docker compose ps -q app) --format '{{.RestartCount}}'
docker compose ps
docker compose logs --tail=20 app
Invoke-RestMethod http://127.0.0.1:8000/db-test
```

Expect one additional restart and successful HTTP and database checks. This simulates process termination. An unhealthy status alone does not trigger unless-stopped.

## 3. AWS operator handoff

Noreen runs the deployment. Coordinate EBS, S3 and LabRole with Nour. Use the approved Ubuntu 24.04 t3.micro instance, Docker Engine and the Compose plugin. Follow the [Ubuntu installation guide](https://docs.docker.com/engine/install/ubuntu/) if required. Run commands from the project root with authorized Docker access. Transfer only reviewed application and deployment files. Exclude local credentials and local database files.

1. Verify the encrypted 5 GB gp3 data volume by device and UUID. Confirm its persistent mount at /mnt/data before creating directories. Ensure Docker starts only after the correct volume mounts on reboot. If mount ordering is unverified, take the stack down before stopping EC2 and start manually after checking the mount.
2. For the core demo, allow TCP 80 from approved clients and restrict SSH to the operator. Leave 5432 and 8000 closed externally. Use the separate HTTPS configuration for the later MCP deployment.
3. Confirm LabInstanceProfile with LabRole, IMDSv2 required and hop limit 2. Keep S3 private. Never copy AWS keys into the image or .env.

```bash
docker version
docker compose version
lsblk -f
findmnt --mountpoint /mnt/data
```

Stop if the expected volume is absent. After verifying the device, prepare an EC2-only configuration.

```bash
mountpoint -q /mnt/data && sudo mkdir -p /mnt/data/postgres
umask 077
test -f .env || cp .env.example .env
chmod 600 .env
cp -n compose.yaml compose.aws.yaml
```

Edit .env with fresh database credentials for a new database, POSTGRES_DATA_PATH=/mnt/data/postgres, STORAGE_BACKEND=s3, AWS_REGION=us-east-1 and the approved S3_BUCKET_NAME. Preserve existing credentials on redeployment.

In compose.aws.yaml replace the app port entry 127.0.0.1:8000:8000 with "80:8000". Keep the database port unpublished. The current app environment passes only DATABASE_URL. For the integrated application, retain that entry and add these sibling entries under app.environment after checking the final variable names with Hana.

```yaml
      STORAGE_BACKEND: ${STORAGE_BACKEND}
      AWS_REGION: ${AWS_REGION}
      S3_BUCKET_NAME: ${S3_BUCKET_NAME}
```

Confirm the final image contains the application dependencies and follow Hana's schema initialization instructions. Resolve any database driver URL changes before deployment. Environment variables alone cannot add S3 functionality to the prototype.

```bash
export COMPOSE_FILE=compose.aws.yaml
docker compose config --quiet &&
  mountpoint -q /mnt/data &&
  test -d /mnt/data/postgres &&
  docker compose up -d --build --wait
docker compose ps
docker inspect "$(docker compose ps -q db)" --format '{{range .Mounts}}{{.Source}} -> {{.Destination}}{{end}}'
curl -fsS http://127.0.0.1/health
docker stats --no-stream
```

Set COMPOSE_FILE again in each new EC2 shell. Verify /mnt/data/postgres maps to /var/lib/postgresql/data. Test the public endpoint from an approved client. Create and retrieve a synthetic report with a photo, confirm the private S3 object and record its report ID. After a verified backup, repeat retrieval after container recreation and an approved EC2 stop/start. Recheck the mount and current public IP. Save sanitized results in evidence.

## 4. Troubleshooting and shutdown

| Symptom | Action |
|---|---|
| Port already allocated | Run docker ps and identify the owner. Stop only a confirmed obsolete test container. |
| Missing uvicorn or psycopg | Check saved requirements.txt and rebuild the app. |
| Database connection fails | Check db health, db:5432 and matching initialized credentials. Review docker compose logs --tail=50 db locally. |
| Data appears missing | Stop writes and verify mount source, database name and EBS UUID before proceeding. |
| Service exits repeatedly | Inspect docker compose logs --tail=50 app and resource usage. Check for memory pressure before changing limits. |

Use docker compose stop for a planned pause or docker compose down to remove the stack while retaining bind-mounted files. Preserve backups and evidence. Coordinate EC2 shutdown and billable resource cleanup with the designated AWS operator. Never remove the data directory as a troubleshooting step.

AI assistance was used to draft this guide. Verify the integrated deployment with the team before submission.
