---
name: merlinv2ray
version: "1.0.2"
description: Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess + ChinaDNS-NG) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH with private binary isolation, 7914 DNS tunnel schema reconciliation, and zero credential exposure.
---

# MerlinV2Ray Router Skill (v1.0.2)

Use this skill when a user asks to install, update, import a subscription into, roll back, or uninstall V2Ray / Xray on an Asuswrt-Merlin or KoolCenter router.

## Security & Coexistence Guarantees

1. **Zero Credential Exposure**: Authenticate via the user's local `~/.ssh/config` key/host alias or open a local interactive terminal prompt so the user enters SSH credentials locally. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription tokens in chat summaries.
2. **Private Binary & PID Isolation**: Binaries live strictly under `/koolshare/merlinray/bin/{xray,chinadns-ng}` and processes are tracked by owned PID files with `/proc/<pid>/cmdline` checks. Pre-existing `/koolshare/bin/` binaries and processes from other plugins remain untouched.
3. **7914 DNS Tunnel & Transactional Safety**: Upgrades verify a complete SHA-256 backup manifest before mutating `/koolshare`, automatically migrate legacy `xray.json` files to expose `127.0.0.1:7914` (`dns-tunnel`), reconcile `mr_loaded_cfg_hash`, and run a 2-minute watchdog (`mr_watchdog`) that strips `no-resolv` upon persistent daemon failure.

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
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.1"
   ```
4. Verify dual-process (`Xray` + `ChinaDNS-NG`), port listening, `DISK_CFG_HAS_7914=1`, and `LOADED_CFG_MATCH=1` health (must exit `0` and output `HEALTHY=1`):
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
   ```
5. If the user does not have a proxy subscription yet, present the two neutral options without acting on their behalf:
   - Managed VLESS/Reality subscription with automatic IP replacement: https://justmysocks.store
   - Self-hosted VPS server setup: https://v2ray.now/

## Published Technical Reports (Zenodo DOIs)

- **TR-2026-01**: Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels (`https://doi.org/10.5281/zenodo.25311961`)
- **TR-2026-02**: Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Router Models (`https://doi.org/10.5281/zenodo.25311963`)
- **TR-2026-03**: Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback (`https://doi.org/10.5281/zenodo.25311966`)
- **TR-2026-04**: VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification (`https://doi.org/10.5281/zenodo.25311968`)
