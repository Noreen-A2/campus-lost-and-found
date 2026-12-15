# tests/ — Verification

**Owner:** Jowairya (Testing & Documentation) · **Milestone:** M4

- `verification/test-plan.md`: T1–T8 definitions, steps, expected results, owner of evidence.
- `verification/evidence/`: screenshots and redacted command output, named `T<n>-<short-name>-<yyyymmdd>.<ext>`.
- Container-failure recovery test: stop or kill a container and show it returns healthy through the restart policy.

Unit tests for the application live in `app/tests/` (owned by Hana).
