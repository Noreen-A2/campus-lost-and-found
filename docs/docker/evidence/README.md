# Campus Lost and Found | Local Docker evidence
Ali Hassan Hezema · CSE363 · Prototype tests

| Files | Observed result |
|---|---|
| `health-check-and-resource-limits.png` | Both services healthy. App and database limits of 256 and 384 MiB. Only the app publishes a host port. |
| `before-recreation.png`, `after-recreation.png` | PostgreSQL row 1 remained after Compose down and up. |
| `before-nonroot.png`, `after-nonroot.png` | Application UID changed from 0 to 10001. |
| `before-restart.png`, `after-restart.png` | Initial counter is cropped. Final count is 1. Logs show shutdown, startup and HTTP 200 responses. |
| `build-timing.png`, `build-results.csv` | Three paired rebuilds. Mean fell from 25.23 to 0.96 seconds, a 96.20% reduction. |

## Additional observations transcribed from local terminal output
These are supplied measurements, not new runs or screenshots.

| Image ID | Base | Disk usage | App memory |
|---|---|---:|---:|
| ed9792e24b0b | Python 3.12 | 1.68 GB | 55.88 MiB |
| 61922fa3fbc8 | Python 3.12 slim | 233 MB | 60.83 MiB |

The displayed size fell by approximately 86.13%. Memory snapshots had different uptimes. Both services reported 750000000 NanoCPUs and unless-stopped. GET /db-test returned Connected with result 1 during integration testing.

For final integration, capture the image listing, database response and uncropped restart counters. Verify EBS separately on EC2.
