# Docker optimization results

**CSE363 · Campus Lost and Found · Task 15**  
Ali Hassan Hezema (23101422) · Docker & Deployment  
Local prototype · December 2026

The slim Python image reduced reported disk usage by **86.13%**. Reordering the Dockerfile so that code edits preserved the dependency layer reduced mean rebuild time by **96.19%** across three paired trials. These results apply to the temporary FastAPI application running on Docker Desktop.

## 1. Reducing image size

We changed only the base image in the Dockerfile. Both builds used Python 3.12, the same application source and requirements file, and a non-root application user (UID 10001). The comparison uses the full image tagged `before-slim`. The earlier `baseline` tag predates database integration and would confound the comparison.

| Metric | python:3.12 | python:3.12-slim |
|---|---:|---:|
| Image ID | ed9792e24b0b | 61922fa3fbc8 |
| Docker-reported disk usage | 1.68 GB | 233 MB |
| Application memory | 55.88 MiB | 60.83 MiB |
| PostgreSQL memory | 28.12 MiB | 27.80 MiB |
| Application and database health | Both healthy | Both healthy |

Using decimal units, the displayed difference was approximately 1,447 MB. The reduction was (1,680 − 233) / 1,680 × 100 = **86.13%**. Docker rounds displayed sizes and images may share layers, so this difference does not measure free space recovered on the host.

The application used 4.95 MiB more memory in the second snapshot. The snapshots were taken at different uptimes (roughly two minutes and 36 seconds). One sample per image cannot establish a sustained memory change. The slim build also downloaded new layers, so the two initial build times were unsuitable for a controlled timing comparison.

## 2. Reusing the dependency layer

Both variants used python:3.12-slim. In `docs/docker/benchmarks/Dockerfile.no-cache-order`, the application source was copied before installing dependencies. In `Dockerfile`, requirements were copied and installed first, followed by the application source. Both builds used the Docker cache. The pip flag `--no-cache-dir` affects pip's own cache.

We built both variants once to warm the cache and excluded those runs. Each trial changed one temporary Python comment under `app/` while leaving requirements unchanged. PowerShell Measure-Command timed each docker build, always running the original order first. The timing excludes container startup.

| Trial | Source copied first (s) | Dependencies installed first (s) |
|---|---:|---:|
| 1 | 32.81 | 1.19 |
| 2 | 15.83 | 0.85 |
| 3 | 27.05 | 0.84 |
| **Mean** | **25.23** | **0.96** |

Mean time saved per source-only rebuild was **24.27 seconds**. The reduction was (25.23 − 0.96) / 25.23 × 100 = **96.19%**. A source edit invalidated the installation layer in the first variant. The second variant could reuse it. Changing requirements would still trigger installation.

## Reproduction and final validation

Run from the project root in PowerShell with Docker Desktop on Linux containers. The original measurements used Docker 29.10.1 and Compose v5.8.1.

1. Build the full and slim images with the same code and pinned dependencies. Record image IDs and disk usage with `docker images campus-app`.
2. Run each version separately with the same Compose limits. Check `docker compose ps`, `docker compose exec app id`, /health and /db-test. Sample `docker stats --no-stream` repeatedly at matched uptimes and load.
3. Warm both build variants, then time these commands after each unique source-only edit. Keep the edit identical within each pair.

```powershell
docker build -q -f docs/docker/benchmarks/Dockerfile.no-cache-order -t campus-app:uncached-order .
docker build -q -f Dockerfile -t campus-app:cached-order .
```

Keep the trial data in `docs/docker/evidence/build-results.csv` and retain screenshots of both image sizes and memory readings. Repeat the tests on the integrated application before final submission. Alternate build order to limit timing bias. Network variation during pip installation and the small sample limit generalization. No EC2 performance measurements are claimed.

**Recommendation.** Keep the slim base and install dependencies before copying the source, subject to testing the final application's native dependencies on the slim image.

**AI assistance.** ChatGPT assisted with the Docker configuration, benchmark procedure and report drafting. The measurements were supplied from local terminal runs.
