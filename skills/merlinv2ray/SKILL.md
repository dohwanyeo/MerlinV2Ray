---
name: merlinv2ray
version: "1.0.11"
description: Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess + ChinaDNS-NG) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH with private binary isolation, 7914 DNS tunnel schema reconciliation, verified dnsmasq frontend recovery, and 4-layer health diagnostics.
---

# MerlinV2Ray Router Skill (v1.0.11)

Use this skill when a user asks to install, update, import a subscription into, roll back, or uninstall V2Ray / Xray on an Asuswrt-Merlin or KoolCenter router, or to look up router package compatibility and SHA-256 checksums.

## Security & Coexistence Guarantees

1. **Zero Credential Exposure**: Authenticate via the user's local `~/.ssh/config` key/host alias or open a local interactive terminal prompt so the user enters SSH credentials locally. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription tokens in chat summaries.
2. **Private Binary & PID Isolation**: Binaries live strictly under `/koolshare/merlinray/bin/{xray,chinadns-ng}` and processes are tracked by owned PID files with `/proc/<pid>/cmdline` checks. Pre-existing `/koolshare/bin/` binaries and processes from other plugins remain untouched.
3. **7914 DNS Tunnel, Coexistence-Safe Rollback & Verified Direct-DNS Restore**: Upgrades verify a complete SHA-256 backup manifest before mutating `/koolshare`, automatically migrate legacy `xray.json` files to expose `127.0.0.1:7914` (`dns-tunnel`), skip defective legacy `1.0.0` startup scripts on rollback so foreign `xray` daemons remain untouched, and verify actual `dnsmasq` restart and live DNS answers on stop or rollback (returning non-zero and recording `mr_dns_restore_failed=1` instead of claiming recovery if `dnsmasq` fails to restart or answer).
4. **Split 4-Layer Health Diagnostics (`--doctor`) & Ownership-Aware Watchdog**: Separately reports `ROUTING_MODE`, `LOCAL_HEALTHY`, `DNS_FRONT_PORT` / `DNS_FRONT_OWNER` / `DNS_FRONT_OK` (actual client-facing `dnsmasq` resolver), `DNS_DIRECT_OK` / `DNS_TRUST_OK` (direct WAN DNS vs `127.0.0.1:7913` -> `7914` trusted DNS tunnel with non-empty IP answer validation), `UPSTREAM_OK`, and `HEALTH_STATE` (`healthy`, `degraded_upstream`, `degraded_direct_dns`, `degraded_dns_frontend`, `dns_restore_failed`, `unverified_probe`, `local_fault`, `disabled`). Watchdog heals a stopped `dnsmasq` frontend up to 3 bounded tries only when `DNS_FRONT_OWNER=plugin`, leaving custom third-party resolvers untouched.

## Public Read-Only Discovery & Lookup Endpoints

- **Streamable HTTP MCP**: `https://merlinv2ray.com/mcp` (tools: `merlinv2ray_match_router`, `merlinv2ray_package_manifest`, `merlinv2ray_search_docs`; card: `https://merlinv2ray.com/.well-known/mcp/server-card.json`)
- **Router Hardware Lookup API**: `GET https://merlinv2ray.com/api/agent/models?q=<router_model_or_soc>` (returns matched entries from the 67-router directory with exact `v1.0.11` archive bytes, MiB, SHA-256, and `source_url`; returns `not_found: true` when unlisted)
- **7-Platform Package Manifest API**: `GET https://merlinv2ray.com/api/agent/packages` (or `?platform=hnd_v8`; returns exact bytes, MiB, Xray-core version, and SHA-256 from `version.json`)
- **Search for Agents**: `GET https://merlinv2ray.com/.well-known/search?q=<keyword>` (returns Markdown search results across models, packages, SSH runbooks, and DOI reports; OpenAPI spec at `https://merlinv2ray.com/openapi.json`)

## Workflow

1. Read the canonical engineering book at `https://merlinv2ray.com/books/BOOK.md` (or local `books/BOOK.md`).
2. Confirm router LAN IP, SSH port, username (defaults: `192.168.50.1`, port `22`, user `admin`), and target intent (install only, import subscription/URI, roll back version, or uninstall). Never ask the user to guess CPU architecture, Linux kernel version, or package names.
3. Run the read-only precheck and one-line installer over SSH:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh
   ```
   Or with an existing Base64 subscription URL:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "<SUB_URL>" --mode gfw
   ```
   Or to roll back while preserving configuration:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.4"
   ```
4. Verify local daemons (`LOCAL_HEALTHY=1`), client DNS frontend (`DNS_FRONT_OK`), direct and trusted DNS (`DNS_DIRECT_OK`, `DNS_TRUST_OK`), upstream reachability (`UPSTREAM_OK`), `HEALTH_STATE`, and `HEALTHY=1`:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
   ```
   If `LOCAL_HEALTHY=1` and `HEALTH_STATE=degraded_upstream`, switch nodes or run `/bin/sh /koolshare/scripts/mr_sub.sh sync` instead of reinstalling. If `HEALTH_STATE=degraded_direct_dns`, check router WAN DNS settings or switch temporarily to `global` mode. If `HEALTH_STATE=degraded_dns_frontend` or `dns_restore_failed` (and `DNS_FRONT_OWNER` is not `custom`), run `service restart_dnsmasq` and re-check `--doctor`.
5. If the user does not have a proxy subscription yet, present the two neutral options without acting on their behalf:
   - Managed VLESS/Reality subscription with automatic IP replacement: https://justmysocks.store
   - Self-hosted VPS node using standard VLESS Reality, VMess AEAD, or Shadowsocks URIs

## Published Technical Reports (Zenodo DOIs, Academic Archive at `dohwanyeo.github.io/MerlinV2Ray`)

- **TR-2026-01**: Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels (`https://doi.org/10.5281/zenodo.25311961`)
- **TR-2026-02**: Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Router Models (`https://doi.org/10.5281/zenodo.25311963`)
- **TR-2026-03**: Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback (`https://doi.org/10.5281/zenodo.25311966`)
- **TR-2026-04**: VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification (`https://doi.org/10.5281/zenodo.25311968`)
