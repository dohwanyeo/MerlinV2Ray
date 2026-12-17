---
name: merlinv2ray
version: "1.0.1"
description: Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess + ChinaDNS-NG) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH with private binary isolation and zero credential exposure.
---

# MerlinV2Ray Router Skill (v1.0.1)

Use this skill when a user asks to install, update, import a subscription into, roll back, or uninstall V2Ray / Xray on an Asuswrt-Merlin or KoolCenter router.

## Security & Coexistence Guarantees

1. **Zero Credential Exposure**: Authenticate via the user's local `~/.ssh/config` key/host alias or open a local interactive terminal prompt so the user enters SSH credentials locally. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription tokens in chat summaries.
2. **Private Binary & PID Isolation**: Binaries live strictly under `/koolshare/merlinray/bin/{xray,chinadns-ng}` and processes are tracked by owned PID files with `/proc/<pid>/cmdline` checks. Pre-existing `/koolshare/bin/` binaries and processes from other plugins remain untouched.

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
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.0"
   ```
4. Verify dual-process (`Xray` + `ChinaDNS-NG`) and config health (must exit `0` and output `HEALTHY=1`):
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
   ```
5. If the user does not have a proxy subscription yet, present the two neutral options without acting on their behalf:
   - Managed VLESS/Reality subscription with automatic IP replacement: https://justmysocks.store
   - Self-hosted VPS server setup: https://v2ray.now/
