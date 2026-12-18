# Azure Deployment Guide

## Project Information

- Project: Campus Lost and Found
- Course: CSE363 – Cloud Computing
- Prepared by: Ali Hassan Hezema
- Student ID: 23101422
- Role: Docker and Deployment

## 1. Overview

This guide describes how to deploy the Campus Lost and Found
application on an Azure Virtual Machine using Docker Compose,
PostgreSQL, Azure Managed Disk, and Azure Blob Storage.

## 2. Prerequisites

- Azure Virtual Machine running Ubuntu
- Docker Engine and Docker Compose
- Azure Managed Disk mounted at /mnt/data
- Private Azure Blob Storage container
- TCP port 80 allowed for authorized clients
- PostgreSQL port 5432 blocked from external access
- Integrated application with Azure Blob Storage support

## 3. Verify Docker Installation

```bash
docker --version
docker compose version
```

## 4. Verify Managed Disk

```bash
lsblk -f
findmnt --mountpoint /mnt/data
```

Confirm that the expected Azure Managed Disk is mounted
before creating the PostgreSQL directory.

```bash
mountpoint -q /mnt/data && sudo mkdir -p /mnt/data/postgres
```

## 5. Environment Configuration

Create the environment file on the Azure VM.

```bash
cp -n .env.azure.example .env.azure
chmod 600 .env.azure
nano .env.azure
```

Configure the following variables:

- POSTGRES_DB
- POSTGRES_USER
- POSTGRES_PASSWORD
- POSTGRES_DATA_PATH
- STORAGE_BACKEND
- AZURE_STORAGE_CONTAINER
- AZURE_STORAGE_CONNECTION_STRING

Use azure_blob as the storage backend and
/mnt/data/postgres as the database storage path.

Never commit or publicly share real credentials.

## 6. Validate Docker Compose

```bash
docker compose --env-file .env.azure -f compose.azure.yaml config --quiet
```

## 7. Deploy Application

Verify the disk mount before starting the services.

```bash
mountpoint -q /mnt/data && docker compose --env-file .env.azure -f compose.azure.yaml up -d --build
```

## 8. Verify Deployment

```bash
docker compose --env-file .env.azure -f compose.azure.yaml ps
docker stats --no-stream
curl -f http://localhost/health
```

Expected results:

- Application container is healthy.
- PostgreSQL container is healthy.
- Application is accessible through port 80.
- Database port 5432 is not published.
- Resource limits are applied.

## 9. Verify Non-Root Execution

```bash
docker compose --env-file .env.azure -f compose.azure.yaml exec app id
```

Expected application user:

```text
uid=10001(appuser)
```

## 10. Verify Persistent Storage

1. Create a test report.
2. Record its unique ID.
3. Stop and remove the containers.
4. Verify the Managed Disk mount.
5. Recreate the containers.
6. Confirm that the original report still exists.

## 11. Verify Azure Blob Storage

1. Upload a synthetic test image through the application.
2. Verify that the image exists in Azure Blob Storage.
3. Confirm that anonymous access is denied.
4. Verify authorized image retrieval.
5. Confirm that the image remains accessible after
   container recreation.

## 12. Security and Reliability

- Non-root application execution
- Internal database communication
- Private Blob Storage container
- Environment-based configuration
- Container health checks
- Automatic restart policies
- CPU and memory limits
- Persistent database storage

## 13. Troubleshooting

```bash
docker compose --env-file .env.azure -f compose.azure.yaml logs --tail=50
```

Check container health, environment variables, disk mounts,
network configuration, and storage permissions.

Remove sensitive information before sharing logs.

## 14. Shutdown

```bash
docker compose --env-file .env.azure -f compose.azure.yaml down
```

Removing containers preserves database files stored on
the mounted Managed Disk.

Coordinate Azure resource cleanup with the Azure operator
to avoid unnecessary charges.

## 15. Validation Status

Docker Compose configuration validation passed locally ([screenshot](evidence/azure-compose-validation.png)).

Live Azure deployment, Blob Storage integration, Managed
Disk persistence, and recovery testing remain pending
team integration.