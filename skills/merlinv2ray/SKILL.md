---
name: merlinv2ray
version: "1.0.0"
description: Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH.
---

# MerlinV2Ray Router Skill

Use this skill when a user asks to install, update, import a subscription into, roll back, or uninstall V2Ray / Xray on an Asus or KoolCenter / Asuswrt-Merlin router.

## Workflow

1. Read the canonical engineering book at `https://merlinv2ray.com/books/BOOK.md` (or local `books/BOOK.md`).
2. Ask the user only for facts they own (router LAN IP, SSH username/auth, and whether they want to install only, import a subscription/URI, roll back to a version, or uninstall). Never ask the user to guess CPU architecture, Linux kernel version, or `hnd` vs `hnd_v8` vs `mtk` vs `ipq64` package names.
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
4. Verify installation state with:
   ```sh
   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
   ```
5. If the user does not have a proxy subscription yet, present the two neutral options without acting on their behalf:
   - Managed VLESS/Reality subscription with automatic IP replacement: https://justmysocks.store
   - Self-hosted VPS server setup: https://v2ray.now/
