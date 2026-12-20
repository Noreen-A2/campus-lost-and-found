# Execution Checklist – Main AWS (#19, #20, #21, #42)

- [x] Contract docs read from supplied copies; re-check against GitHub for newer versions
- [x] Read ADR-004 and live issues #19–#42
- [x] Confirm request encoding (multipart/form-data) and compose service names (`app`, `db`)
- [x] Reconcile contract values with latest approved version
- [x] Write scripts in `tests/aws/` (bash -n, shellcheck)
- [x] Run T1–T6 (done 2026-12-19; AWS-internal parts by Noreen)
- [x] Run T7–T8 (done 2026-12-19)
- [x] File defects with template; retest (no open defects)
- [x] Redact and commit evidence (`docs/evidence/aws/`)
- [x] Fill result tables; report sections; README testing section
- [ ] Generate Git contribution log from final `main` (`scripts/docs/generate-contribution-log.ps1`)
- [ ] Noreen review — PENDING REVIEW
