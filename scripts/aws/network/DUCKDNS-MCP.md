# DuckDNS + MCP HTTPS handoff (Jana, issue #33)

1. Register a free subdomain manually at https://www.duckdns.org/ while signed in; choose a unique label and keep the DuckDNS token private. The script must not create accounts or store tokens in Git.
2. Put `DUCKDNS_DOMAIN` and `DUCKDNS_TOKEN` in the untracked root `infra.env` only. Never paste the token into chat, screenshots, issue comments or commits.
3. Maryam's EC2 restart script must refresh the DuckDNS A record with the instance's current public IPv4 after every restart (no Elastic IP). The update URL uses `https://www.duckdns.org/update?domains=$DUCKDNS_DOMAIN&token=$DUCKDNS_TOKEN&ip=$PUBLIC_IP`; treat `OK` as success and never echo the token.
4. Ali supplies Caddy built with the DuckDNS DNS module and DNS-01 config. Jana's `update-sg-mcp-https.sh` creates a dedicated SG with TCP 443 from Internet and TCP 22 from admin `/32`; attach it only during the MCP sync after Noreen confirms. This is separate from the core HTTP SG. No 8000, 8001 or 5432 ingress.
5. Noreen executes AWS changes. Public MCP URL should be `https://<domain>/mcp`. Validate certificate and remote access with Jowairya. This repository does not claim a live DuckDNS registration or live endpoint.
