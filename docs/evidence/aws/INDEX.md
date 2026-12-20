# AWS evidence index

Logs from the 2026-12-19 lab runs, redacted by the scripts (IPv4 addresses, 12-digit account IDs). `ec2/` = run on the EC2 instance; `local/` = run from Noreen's operator session. Earlier files for the same test are retained as troubleshooting history; the result tables cite the final runs. Regression summary: `sync2-logs/regression-results.md`. MCP: `../mcp/live-validation-20261220.md`.

| Folder | File | Tests |
|---|---|---|
| ec2 | [docker-validation-20261219.txt](sync2-logs/ec2/docker-validation-20261219.txt) | Docker validation |
| ec2 | [t1_health_and_create-20261219T150233Z.txt](sync2-logs/ec2/t1_health_and_create-20261219T150233Z.txt) | T1 |
| ec2 | [t2_upload_validation-20261219T150233Z.txt](sync2-logs/ec2/t2_upload_validation-20261219T150233Z.txt) | T2 |
| ec2 | [t3_search_and_auth-20261219T150234Z.txt](sync2-logs/ec2/t3_search_and_auth-20261219T150234Z.txt) | T3 |
| ec2 | [t4_versioning_claim-20261219T013842Z.txt](sync2-logs/ec2/t4_versioning_claim-20261219T013842Z.txt) | T4 |
| ec2 | [t4_versioning_claim-20261219T150320Z.txt](sync2-logs/ec2/t4_versioning_claim-20261219T150320Z.txt) | T4 |
| ec2 | [t5_photo_proxy_check-20261219T013940Z.txt](sync2-logs/ec2/t5_photo_proxy_check-20261219T013940Z.txt) | T5.4, T5.5 |
| ec2 | [t5_photo_proxy_check-20261219T150326Z.txt](sync2-logs/ec2/t5_photo_proxy_check-20261219T150326Z.txt) | T5.4, T5.5 |
| ec2 | [t7_container_failure-20261219T031630Z.txt](sync2-logs/ec2/t7_container_failure-20261219T031630Z.txt) | T7 (and T1.2) |
| ec2 | [t8a_verify-20261219T024933Z.txt](sync2-logs/ec2/t8a_verify-20261219T024933Z.txt) | T8-A |
| ec2 | [t8b_s3_recovery-20261219T035544Z.txt](sync2-logs/ec2/t8b_s3_recovery-20261219T035544Z.txt) | T8-B |
| ec2 | [t_seed_marker_data-20261219T013814Z.txt](sync2-logs/ec2/t_seed_marker_data-20261219T013814Z.txt) | Seeding |
| local | [network-boundary-20261219.txt](sync2-logs/local/network-boundary-20261219.txt) | T6 (boundary tests, Jana) |
| local | [t1_health_and_create-20261219T025736Z.txt](sync2-logs/local/t1_health_and_create-20261219T025736Z.txt) | T1 |
| local | [t2_upload_validation-20261219T025744Z.txt](sync2-logs/local/t2_upload_validation-20261219T025744Z.txt) | T2 |
| local | [t3_search_and_auth-20261219T030225Z.txt](sync2-logs/local/t3_search_and_auth-20261219T030225Z.txt) | T3 |
| local | [t5_s3_security-20261219T014303Z.txt](sync2-logs/local/t5_s3_security-20261219T014303Z.txt) | T5.1–T5.3, T5.6 |
| local | [t6_network_iam_boundary-20261219T015158Z.txt](sync2-logs/local/t6_network_iam_boundary-20261219T015158Z.txt) | T6 |
| local | [t6_network_iam_boundary-20261219T020147Z.txt](sync2-logs/local/t6_network_iam_boundary-20261219T020147Z.txt) | T6 |
| local | [t7_container_failure-20261219T031303Z.txt](sync2-logs/local/t7_container_failure-20261219T031303Z.txt) | T7 (and T1.2) |
| local | [t8a_cleanup-20261219T025118Z.txt](sync2-logs/local/t8a_cleanup-20261219T025118Z.txt) | T8-A (cleanup stage) |
| local | [t8a_restore-20261219T021207Z.txt](sync2-logs/local/t8a_restore-20261219T021207Z.txt) | T8-A (restore stage) |
| local | [t8a_restore-20261219T024803Z.txt](sync2-logs/local/t8a_restore-20261219T024803Z.txt) | T8-A (restore stage) |
| local | [t8a_snapshot-20261219T020837Z.txt](sync2-logs/local/t8a_snapshot-20261219T020837Z.txt) | T8-A (snapshot stage) |
