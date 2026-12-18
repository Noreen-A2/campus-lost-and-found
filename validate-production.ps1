$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $env:DOMAIN_NAME='campus-test.duckdns.org'
    $env:DUCKDNS_TOKEN='dummy-validation-only'
    $env:S3_BUCKET_NAME='campus-test-bucket'
    $env:API_TOKENS_JSON='{"validation-only":"readonly"}'
    $env:POSTGRES_PASSWORD='test-only'
    $log = Join-Path $PWD ("docs/docker/evidence/production-validation-" + (Get-Date -Format yyyyMMdd-HHmmss) + ".txt")
    "Local configuration check only | $(Get-Date -Format s)" | Tee-Object -FilePath $log
    $opts = @('compose','--env-file','.env.example','-f','compose.yaml','-f','compose.mcp.yaml','-f','compose.production.yaml','config')
    docker @opts --quiet
    if ($LASTEXITCODE -ne 0) {throw 'Compose validation failed'}
    $raw = docker @opts --format json
    if ($LASTEXITCODE -ne 0) {throw 'Compose rendering failed'}
    $s = ($raw -join [Environment]::NewLine | ConvertFrom-Json).services
    if ($s.app.ports -or $s.db.ports -or $s.mcp.ports -or $s.caddy.ports.Count -ne 1 -or $s.caddy.ports[0].published -ne '443' -or $s.caddy.ports[0].target -ne 443) {throw 'Unexpected port mapping'}
    if ($s.db.volumes[0].source -ne '/mnt/data/postgres' -or $s.db.volumes[0].bind.create_host_path) {throw 'Check EBS source and bind configuration'}
    if ($s.caddy.volumes.source -notmatch 'Caddyfile[.]production$' -and !($s.caddy.volumes.source -match 'Caddyfile[.]production$')) {throw 'Missing production Caddyfile'}
    'PASS Compose | only Caddy publishes 443 | EBS path configured' | Tee-Object -FilePath $log -Append
    docker run --rm --pull=never --network none -e DOMAIN_NAME -e DUCKDNS_TOKEN -v "${PWD}/caddy/Caddyfile.production:/etc/caddy/Caddyfile:ro" campus-caddy:local caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
    if ($LASTEXITCODE -ne 0) {throw 'Caddy validation failed'}
    'PASS Caddy configuration | DNS and public TLS not tested' | Tee-Object -FilePath $log -Append
} finally { Pop-Location }
