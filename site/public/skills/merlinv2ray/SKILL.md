---
name: merlinv2ray
version: "1.0.3"
description: Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess + ChinaDNS-NG) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH with private binary isolation, 7914 DNS tunnel schema reconciliation, verified rollback direct-DNS fallback, and 3-layer health diagnostics.
---

# MerlinV2Ray Router Skill (v1.0.3)

Use this skill when a user asks to install, update, import a subscription into, roll back, or uninstall V2Ray / Xray on an Asuswrt-Merlin or KoolCenter router, or to look up router package compatibility and SHA-256 checksums.

## Security & Coexistence Guarantees

1. **Zero Credential Exposure**: Authenticate via the user's local `~/.ssh/config` key/host alias or open a local interactive terminal prompt so the user enters SSH credentials locally. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription tokens in chat summaries.
2. **Private Binary & PID Isolation**: Binaries live strictly under `/koolshare/merlinray/bin/{xray,chinadns-ng}` and processes are tracked by owned PID files with `/proc/<pid>/cmdline` checks. Pre-existing `/koolshare/bin/` binaries and processes from other plugins remain untouched.
3. **7914 DNS Tunnel, Verified Rollback & Fail-Open Safety**: Upgrades verify a complete SHA-256 backup manifest before mutating `/koolshare`, automatically migrate legacy `xray.json` files to expose `127.0.0.1:7914` (`dns-tunnel`), and independently verify post-rollback daemon, socket, and UDP `7913` DNS health (automatically stripping `no-resolv` and `MERLINRAY` NAT while preserving user nodes if an older release fails to start its resolver).
4. **Split 3-Layer Health Diagnostics (`--doctor`)**: Separately reports `LOCAL_HEALTHY` (local processes, 4 ports, config hash), `DNS_DIRECT_OK` / `DNS_TRUST_OK` (live direct vs `7914` trusted DNS tunnel), `UPSTREAM_OK` (SOCKS5 `23456` upstream reachability), and `HEALTH_STATE` (`healthy`, `degraded_upstream`, `local_fault`, `disabled`). Never reinstall packages or wipe `nodes.tsv` when `LOCAL_HEALTHY=1` and `HEALTH_STATE=degraded_upstream`.

## Public Read-Only Discovery & Lookup Endpoints

- **Streamable HTTP MCP**: `https://merlinv2ray.com/mcp` (tools: `merlinv2ray_match_router`, `merlinv2ray_package_manifest`, `merlinv2ray_search_docs`; card: `https://merlinv2ray.com/.well-known/mcp/server-card.json`)
- **Router Hardware Lookup API**: `GET https://merlinv2ray.com/api/agent/models?q=<router_model_or_soc>` (returns matched entries from the 67-router directory with exact `v1.0.3` archive bytes, MiB, SHA-256, and `source_url`; returns `not_found: true` when unlisted)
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
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.2"
   ```
4. Verify local daemons (`LOCAL_HEALTHY=1`), DNS tunnel (`DNS_TRUST_OK`), upstream reachability (`UPSTREAM_OK`), `HEALTH_STATE`, and `HEALTHY=1`:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
   ```
   If `LOCAL_HEALTHY=1` and `HEALTH_STATE=degraded_upstream`, inform the user that the router plugin is intact while the current upstream node is unreachable, and switch nodes or run `/bin/sh /koolshare/scripts/mr_sub.sh sync` instead of reinstalling.
5. If the user does not have a proxy subscription yet, present the two neutral options without acting on their behalf:
   - Managed VLESS/Reality subscription with automatic IP replacement: https://justmysocks.store
   - Self-hosted VPS server setup: https://v2ray.now/

## Published Technical Reports (Zenodo DOIs, Academic Archive at `dohwanyeo.github.io/MerlinV2Ray`)

- **TR-2026-01**: Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels (`https://doi.org/10.5281/zenodo.25311961`)
- **TR-2026-02**: Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Router Models (`https://doi.org/10.5281/zenodo.25311963`)
- **TR-2026-03**: Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback (`https://doi.org/10.5281/zenodo.25311966`)
- **TR-2026-04**: VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification (`https://doi.org/10.5281/zenodo.25311968`)
