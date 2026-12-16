# DuckDNS + MCP HTTPS handoff (Jana, issue #33)

## Jana's deliverables

1. Register one free subdomain manually at `https://www.duckdns.org/` using the team's agreed label. Registration requires the operator's account; this repository cannot create the account.
2. Keep the DuckDNS token private. Store `DUCKDNS_DOMAIN` and `DUCKDNS_TOKEN` only in the untracked root `infra.env`. Never commit `infra.env`, expose the token in terminal output, screenshots, chat or issue comments.
3. Provide the domain to Maryam and Ali for their DuckDNS refresh/Caddy DNS-01 configuration.
4. Prepare the dedicated MCP SG with `update-sg-mcp-https.sh`; it permits TCP 443 from Internet and TCP 22 only from the admin `/32`. Noreen must apply/attach it during the approved MCP deployment sync.
5. Confirm DNS resolves to the current EC2 public IPv4 after Maryam's restart/update workflow; record redacted evidence.

## Ownership and limits

- Noreen is the only AWS operator. Jana must not run AWS provisioning from a personal account.
- Maryam owns the EC2 restart script and periodic DuckDNS A-record refresh after public IP changes.
- Ali owns Caddy with the DuckDNS DNS module and the public HTTPS `/mcp` route.
- Jowairya owns remote endpoint/certificate tests.
- No inbound 8000, 8001 or 5432 rules. Port 80 stays closed for the MCP TLS endpoint when DNS-01 is used, unless Noreen approves another documented design.

**Status:** Domain registration, SG application, DNS resolution, certificate issuance and remote HTTPS reachability are not claimed until the team captures live evidence.
