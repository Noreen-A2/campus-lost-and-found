<#
.SYNOPSIS
  Generates docs/reports/git-contribution-log.md (issue #42) from the real history of main.
.DESCRIPTION
  READ-ONLY on GitHub and Git: it calls `gh api` / `gh pr list` (GET only) and writes ONE local file.
  It never pushes, never touches the deployed app, AWS, Azure or any other file.
  Output contains GitHub usernames only: no real names, emails or student IDs.
.EXAMPLE
  # 1) see who committed (usernames + counts)
  .\scripts\docs\generate-contribution-log.ps1 -ListAuthors
  # 2) generate, mapping each username to a role code
  .\scripts\docs\generate-contribution-log.ps1 -Map 'user1=arch','user2=net','user3=iam','user4=app','user5=docker','user6=auto','user7=test'
  Role codes: arch=Solution architect & AWS operator, net=Compute & networking, iam=Identity & storage,
              app=Application development, docker=Docker, deployment & MCP server,
              auto=Automation, cost & AI agent, test=Testing & documentation
  Requires: GitHub CLI (`winget install GitHub.cli`, then `gh auth login`).
#>
[CmdletBinding()]
param(
  [string]$Repo = 'Noreen-A2/campus-lost-and-found',
  [string]$Branch = 'main',
  [string[]]$Map = @(),
  [switch]$ListAuthors,
  [string]$Out = 'docs/reports/git-contribution-log.md'
)
$ErrorActionPreference = 'Stop'
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub CLI (gh) not found. Install it and run: gh auth login' }

# ---- commits on the branch: sha, login, date, subject, parent count (TSV) ----
# No double quotes in the jq program: Windows PowerShell 5.1 strips them when calling native programs.
$jq = '.[] | [.sha, .author.login, .commit.author.date, .commit.message, (.parents | length)] | @tsv'
$lines = & gh api "repos/$Repo/commits?sha=$Branch&per_page=100" --paginate --jq $jq
if ($LASTEXITCODE -ne 0) { throw 'gh api failed (are you logged in? run: gh auth login)' }
$commits = foreach ($l in $lines) {
  if ([string]::IsNullOrWhiteSpace($l)) { continue }
  $f = $l -split "`t"
  [pscustomobject]@{ Sha = $f[0]; Login = $f[1]; Date = [datetime]$f[2]; Subject = ($f[3] -split '\\n')[0]; Parents = [int]$f[4] }
}
if (-not $commits) { throw "No commits found for $Repo@$Branch" }
$head = ($commits | Select-Object -First 1).Sha.Substring(0, 7)

if ($ListAuthors) {
  Write-Host "Commits on $Repo@$Branch (head $head):"
  $commits | Group-Object { if ($_.Login) { $_.Login } else { '(not linked to a GitHub account)' } } |
    Sort-Object Count -Descending | ForEach-Object { '{0,5}  {1}' -f $_.Count, $_.Name }
  return
}

# ---- role codes ----
$roles = [ordered]@{
  arch   = @{ Name = 'Solution architect & AWS operator';      Issues = '#1-3, 22, 23, 25, 32, 43' }
  net    = @{ Name = 'Compute & networking';                   Issues = '#4-6, 26, 33, 44' }
  iam    = @{ Name = 'Identity & storage';                     Issues = '#7-9, 27, 34, 41, 44' }
  app    = @{ Name = 'Application development';               Issues = '#10-12, 28, 35' }
  docker = @{ Name = 'Docker, deployment & MCP server';        Issues = '#13-15, 29, 36, 38' }
  auto   = @{ Name = 'Automation, cost & AI agent';            Issues = '#16-18, 30, 37, 39' }
  test   = @{ Name = 'Testing & documentation';                Issues = '#19-21, 24, 31, 40, 42' }
}
$loginToRole = @{}
foreach ($m in $Map) {
  $kv = $m -split '=', 2
  if ($kv.Count -ne 2 -or -not $roles.Contains($kv[1])) { throw "Bad -Map entry '$m'. Use login=code with code in: $($roles.Keys -join ', ')" }
  $loginToRole[$kv[0].ToLower()] = $kv[1]
}
if ($loginToRole.Count -eq 0) { throw 'Pass -Map (run -ListAuthors first to see the usernames).' }

# ---- merged PRs ----
$prs = & gh pr list --repo $Repo --state merged --base $Branch --limit 500 --json number,title,author,mergedAt,headRefName | ConvertFrom-Json
$cc = '^(feat|fix|docs|test|infra|chore|refactor|ci|build|perf|style)(\([^)]+\))?!?: '

function Clean([string]$s) { ($s -replace '\|', '/') -replace '\s+', ' ' }

$rows = New-Object System.Collections.Generic.List[string]
$missing = @()
$unmapped = ($commits | Where-Object { -not $_.Login -or -not $loginToRole.ContainsKey($_.Login.ToLower()) }).Count
foreach ($code in $roles.Keys) {
  $logins = @($loginToRole.GetEnumerator() | Where-Object { $_.Value -eq $code } | ForEach-Object { $_.Key })
  if ($logins.Count -eq 0) { $missing += $roles[$code].Name; continue }
  $mine = @($commits | Where-Object { $_.Login -and ($logins -contains $_.Login.ToLower()) })
  $disp = (@($mine | ForEach-Object { $_.Login } | Sort-Object -Unique) -join ', '); if (-not $disp) { $disp = $logins -join ', ' }
  $own = @($mine | Where-Object { $_.Parents -lt 2 })
  $merges = @($mine | Where-Object { $_.Parents -ge 2 })
  $conv = @($own | Where-Object { $_.Subject -match $cc }).Count
  $myPrs = @($prs | Where-Object { $_.author.login -and ($logins -contains $_.author.login.ToLower()) } | Sort-Object number)
  $prRefs = if ($myPrs.Count) { ($myPrs | ForEach-Object { '#' + $_.number }) -join ', ' } else { 'none' }
  $titles = if ($myPrs.Count) { (($myPrs | Select-Object -First 4 | ForEach-Object { Clean $_.Title }) -join '; ') } else { 'no merged PRs authored' }
  $first = if ($mine.Count) { ($mine | Sort-Object Date | Select-Object -First 1) } else { $null }
  $last = if ($mine.Count) { ($mine | Sort-Object Date | Select-Object -Last 1) } else { $null }
  $refs = if ($first) { '{0}..{1} ({2:yyyy-MM-dd} to {3:yyyy-MM-dd})' -f $first.Sha.Substring(0,7), $last.Sha.Substring(0,7), $first.Date, $last.Date } else { 'none' }
  $rows.Add(('| {0} | {1} | {2} | {3} (+{4} merge) | {5} ({6}/{7} conventional) | {8} | {9} |' -f `
    $roles[$code].Name, $disp, $roles[$code].Issues, $own.Count, $merges.Count, $refs, $conv, $own.Count, $prRefs, $titles))
}

$now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm') + ' UTC'
$md = New-Object System.Text.StringBuilder
[void]$md.AppendLine('# Git Contribution Log (Issue #42)')
[void]$md.AppendLine('')
[void]$md.AppendLine("**Status:** GENERATED from the real history of ``$Branch`` (head ``$head``) on $now. Review by Noreen: PENDING REVIEW.")
[void]$md.AppendLine('')
[void]$md.AppendLine('Source: read-only GitHub API (`gh api repos/<repo>/commits`, `gh pr list --state merged`). Generator: `scripts/docs/generate-contribution-log.ps1`. Only GitHub usernames appear here: no real names, emails or student IDs (final audit #41).')
[void]$md.AppendLine('')
[void]$md.AppendLine('## Per member')
[void]$md.AppendLine('| Area / role | GitHub username | Related issues | Commits on main (own, +merge commits) | First..last commit (conventional ratio) | Merged PRs authored | Contribution (from PR titles) |')
[void]$md.AppendLine('|---|---|---|---|---|---|---|')
foreach ($r in $rows) { [void]$md.AppendLine($r) }
[void]$md.AppendLine('')
[void]$md.AppendLine('## Totals')
$tot = @($commits).Count
$mergesTot = @($commits | Where-Object { $_.Parents -ge 2 }).Count
[void]$md.AppendLine("- Commits on ``$Branch``: $tot ($mergesTot merge commits). Merged PRs into ``$Branch``: $(@($prs).Count).")
[void]$md.AppendLine("- Members with at least one mapped commit: $($roles.Count - $missing.Count) of 7.")
if ($unmapped -gt 0) { [void]$md.AppendLine("- Commits not attributed to a mapped member (bots, unlinked email, other usernames): $unmapped.") }
if ($missing.Count) { [void]$md.AppendLine('- **No username mapped for:** ' + ($missing -join '; ') + '. Re-run with a complete -Map.') }
[void]$md.AppendLine('')
[void]$md.AppendLine('## How this was produced')
[void]$md.AppendLine('1. `.\scripts\docs\generate-contribution-log.ps1 -ListAuthors`, then rerun with `-Map login=role-code,...`.')
[void]$md.AppendLine('2. Merge commits keep each member''s own commits visible (plan 3.1). "Conventional" counts subjects such as `feat(app): ...`; merge commits are excluded from that ratio.')
[void]$md.AppendLine('3. The contribution column quotes the first four PR titles only. For a fuller summary read the diffs: `git log --author=<name> --stat`.')
[void]$md.AppendLine('4. Secrets and PII scan is a separate task (#41); this file records none.')
[void]$md.AppendLine('')
[void]$md.AppendLine('## Sign-off')
[void]$md.AppendLine('Reviewed by: PENDING REVIEW')
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $Out), $md.ToString().Replace("`r`n", "`n"), $utf8)
Write-Host "Wrote $Out (head $head). Review it before committing."
