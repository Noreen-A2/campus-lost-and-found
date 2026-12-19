# Final audit: zero secrets, zero PII, standalone core

**Auditors:** Nour (Identity & Storage) with Noreen · **Issue:** #41 · **Milestone:** M7 (after #21, #31, #40)

**Status: preliminary pass done 2026-12-16; final pass pending.** This file holds the procedure and the interim results. The final pass must be repeated after the last merges, screenshots and videos (#21, #31, #40) and before teardown (#43).

## 1. Procedure

### 1.1 Secret scan of the full Git history (all branches)

```bash
git fetch origin '+refs/heads/*:refs/remotes/origin/*'
gitleaks git --log-opts="--all" --redact -r gitleaks-history.json .   # every commit on every branch
gitleaks dir --redact .                                                # current files
```

Gitleaks does not look inside archives. Extract any committed `.zip` and scan the folder with `gitleaks dir`.

### 1.2 Things gitleaks does not catch

```bash
# Real-looking values in the example files (must stay blank or placeholders)
git grep -nE '^(POSTGRES_PASSWORD|COORDINATOR_CODE|LLM_API_KEY|API_TOKENS_JSON|AZURE_STORAGE_CONNECTION_STRING|DUCKDNS_TOKEN)=.+' -- '*.example'
# Files that must never be tracked
git ls-files | grep -E '(^|/)(\.env|infra\.env)$|\.pem$|\.key$|id_(rsa|ed25519)'
# SAS signatures, presigned signatures, account keys pasted into evidence
git grep -nE 'sig=[A-Za-z0-9%]{20,}|X-Amz-Signature=[0-9a-f]{20,}|AccountKey=' -- docs/evidence
```

### 1.3 PII and synthetic-data check

```bash
git grep -nE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}' -- . ':!*.lock'   # emails in files
git grep -nE '(\+20|01[0125])[0-9 -]{8,}'                                     # Egyptian phone numbers
git grep -nE '\b2[0-9]{7}\b'                                                  # student-ID-like numbers
```

Expected: student IDs appear **only** in the team roster (`README.md`), as the course requires. Reports, contact notes and photos in tests, screenshots and videos are synthetic. Check every image in `docs/evidence/` and every video frame for real names, faces, emails, phone numbers, tokens, account IDs and public IPs.

### 1.4 Standalone core from a fresh clone

```bash
git clone https://github.com/Noreen-A2/campus-lost-and-found clf-audit && cd clf-audit
cp .env.example .env                  # core values only; no AWS, Azure, LLM or MCP values
grep -E '^(LLM_API_KEY|AZURE_STORAGE_CONNECTION_STRING|API_TOKENS_JSON)=' .env   # blank
docker compose up -d --build          # compose.yaml only, no override
curl -s -o /dev/null -w '%{http_code}\n' http://localhost/health    # 200
docker compose ps --format '{{.Name}} {{.Ports}}'                   # db publishes nothing
docker compose down -v
```

Pass: `/health` is 200, only the app publishes a port, and no `mcp` or `caddy` container is started.

## 2. Interim results (2026-12-16)

| Check | Result |
|---|---|
| gitleaks, history of all 12 remote branches | 0 findings |
| gitleaks, working tree | 0 findings |
| gitleaks, files inside `network-review.zip` on `feat/networking` | 0 findings |
| Example files | Placeholders only (`change-me`, blank or `replace-with-...` tokens) |
| `.env` / `infra.env` / keys tracked | None |
| Emails or phone numbers in files | None |
| Student IDs | Only in the `README.md` team roster (expected) |
| Author emails in commit metadata | Personal/university addresses present (info only: normal Git metadata, not a file leak; the team can use the GitHub `noreply` address for future commits) |
| Standalone `docker compose up` | **Blocked:** `compose.yaml` and `Dockerfile` are not on any branch yet (Ali, #13/#14) |
| Screenshots and videos | **Pending:** none committed yet |

## 3. Housekeeping found during the interim pass

- `feat/networking` commits a review bundle (`network-review.zip`, `network-review-bundle.txt`, `REVIEW-RESULTS.md`, `UPDATE-INSTRUCTIONS.txt`) and duplicate scripts at `scripts/*.sh`. They contain no secrets, but should not reach `main`. Jana / Noreen to decide during review.

## 3a. Automated pass on `main` at `d560bd1` (2026-12-19, Claude, cloud sandbox)

| Check | Result |
|---|---|
| gitleaks 8.21.2, history of all branches (163 commits) | 0 findings |
| gitleaks, working tree | 0 findings |
| Example files | Placeholders only (`change-me`, blank values, `API_TOKENS_JSON={}`) |
| `.env` / `infra.env` / keys tracked | None |
| Emails, phone numbers, account IDs, public IPs in files | Synthetic test values only (`example.com`, documentation IP ranges, `123456789012`) |
| Student IDs | `README.md` team roster (expected) and the author line of Ali's `docs/docker/*.md` files; remove those if the team wants IDs only in the roster |
| Live MCP domain | `clf-aiu.duckdns.org` appears in the MCP evidence and README; it is public by design and holds no secret |
| Fresh-clone standalone `docker compose up` | **Pass:** `/health` 200, only `app` publishes a port, no `mcp` or `caddy` container, `/assistant` and `/api/v1` return 404 |
| Screenshots, gallery and video | Reported complete by Noreen on 2026-12-20; **sign-off pending** (not reviewed in this pass) |

## 4. Sign-off (final pass)

| Item | Result | Date | By |
|---|---|---|---|
| History secret scan | | | |
| PII / synthetic-data check incl. screenshots and videos | | | |
| Fresh-clone standalone core | | | |
| Anything rotated or removed | | | |
