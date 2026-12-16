# MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

![MerlinV2Ray Clean Router Architecture](https://merlinv2ray.com/og.png)

[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=flat-square&color=181d27)](https://github.com/dohwanyeo/MerlinV2Ray/releases)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2563eb?style=flat-square)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-7%20Router%20Targets-059669?style=flat-square)](https://merlinv2ray.com/en/#packages)
[![Zero Ads](https://img.shields.io/badge/Router%20Panel-Zero%20Remote%20Ads-181d27?style=flat-square)](https://merlinv2ray.com/en/)

**[简体中文文档](README.md)** | **English** | **[Official Website & Router Matcher (merlinv2ray.com)](https://merlinv2ray.com/en/)** | **[GitHub Pages Spec Mirror](https://dohwanyeo.github.io/MerlinV2Ray/en/)**

**MerlinV2Ray** is a clean, zero-ad, zero-telemetry V2Ray and Xray transparent proxy plugin built for Asuswrt-Merlin and KoolCenter modified Asus router firmware (with `/koolshare` Software Center).

Each platform archive weighs roughly **6 MB** (fitting even tight 15 MB JFFS routers without confusing `full` vs `lite` variants), bundles a trimmed static `Xray` core plus `chinadns-ng`, natively parses Base64 `VLESS Reality`, `VMess`, and `Shadowsocks` subscriptions, and passes WebUI offline upload checks without SSH script workarounds.

---

## One-Sentence AI Deployment (Recommended)

Copy and paste one sentence into **Claude Code, Cursor, Codex, or Windsurf** on your computer:

```text
Install the clean MerlinV2Ray plugin on my Asus router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, and ask me directly if you need my SSH password or subscription URL.
```

### Direct Router SSH One-Liner

```sh
# 1. Auto-detect router SoC/kernel, verify SHA-256, and install latest clean package
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. Install + import Base64 subscription and start GFWList transparent routing
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://your-subscription-url" --mode gfw

# 3. Config-preserving rollback to a pinned version
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.0"

# 4. Print machine-readable diagnostics
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

---

## 7-Platform Direct Offline Packages

All packages use the clean `merlinray` module prefix and never tamper with Software Center scripts, allowing direct WebUI upload under **Software Center -> Offline Install** without keyword-filter errors.

| Platform | ABI & Kernel Gate | Representative Asus / Merlin Models | Direct Edge Download |
| --- | --- | --- | --- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` | RT-AX86U (Pro), RT-AX88U (Pro), GT-AX6000, GT-AX11000 (Pro), RT-BE86U, RT-BE88U, RT-BE96U, GT-BE98 Pro, RT-AC86U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` | TUF-AX3000 (V1/V2), TUF-AX5400, RT-AX58U (V1/V2), RT-AX82U, RT-AX56U V2 (15MB JFFS), RT-AX57, ZenWiFi XT8 | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` | TX-AX6000, TUF-AX4200Q, RT-AX57 Go, ZenWiFi BT8P, ROG GS7 | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` | TUF-BE6500 (Qualcomm Wi-Fi 7 64-bit) | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` | ZenWiFi BD4 (Qualcomm Wi-Fi 7 32-bit) | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` | RT-AX89X (32-bit firmware ABI) | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` | RT-AC68U, RT-AC66U B1, RT-AC88U, RT-AC3100, RT-AC5300, R6300V2 (384/386) | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* Interactive 67-model lookup: <https://merlinv2ray.com/en/#models>
* Checksums & release manifest: [`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## Why MerlinV2Ray

1. **Zero Remote Gist DOM Injection**: `Module_merlinray.asp` makes zero external HTTP calls, eliminating scrolling admin-panel ads and remote unescaped HTML injection risks.
2. **Single ~6 MB Package**: Fits 15 MB JFFS partitions comfortably with adaptive styling across `ASUSWRT`, `ROG`, `TUF`, and `TS` router skins.
3. **Native VLESS Reality & Silent Auto-Sync**: Pure POSIX `awk` + `sh` parser handles `vless://` (Reality, TLS, WS, gRPC, XHTTP), `vmess://`, and `ss://` with 6-hour cron sync for seamless upstream IP rotation.
4. **5-Gate Automated CI Verification**: Every release passes SoftCenter contract validation, symmetric iptables teardown checks, `qemu-user-static` (`armv5`, `armv7`, `arm64`) `xray run -test` validation, and full BusyBox `ash` lifecycle simulation.

---

## Companion Subscription & Self-Hosted Server

* **Managed VLESS Reality Subscription**: **[Just My Socks](https://justmysocks.store)** (official BandwagonHost CN2 GIA / Hong Kong CMI service with free automatic IP replacement and ready-to-paste Base64 VLESS Reality subscriptions).
* **Self-Hosted VPS Server**: **[v2ray.now](https://v2ray.now/)** (sister open-source project [`dohwanyeo/V2Ray`](https://github.com/dohwanyeo/V2Ray) for 1-prompt TLS-camouflaged VPS server deployment).

---

## License

Released under the [GNU General Public License v3.0](LICENSE).
