# MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers (v1.0.1)

![MerlinV2Ray Clean Router Architecture](https://merlinv2ray.com/og.png)

[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=flat-square&color=181d27)](https://github.com/dohwanyeo/MerlinV2Ray/releases)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2563eb?style=flat-square)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-7%20Router%20Targets-059669?style=flat-square)](https://merlinv2ray.com/en/#packages)
[![Zero Ads](https://img.shields.io/badge/Router%20Panel-Zero%20Remote%20Ads-181d27?style=flat-square)](https://merlinv2ray.com/en/)

**[简体中文文档](README.md)** | **English** | **[Official Website & Router Matcher (merlinv2ray.com)](https://merlinv2ray.com/en/)** | **[GitHub Pages Spec Mirror](https://dohwanyeo.github.io/MerlinV2Ray/en/)**

**MerlinV2Ray (`v1.0.1`)** is a clean, zero-ad V2Ray and Xray transparent proxy plugin built for Asuswrt-Merlin and KoolCenter modified router firmware (with `/koolshare` Software Center).

Each platform archive measures **5.5 to 7.3 MiB** (`>= 10 MiB` free `/jffs` space recommended), isolates all binaries inside `/koolshare/merlinray/bin/` so coexisting plugins in `/koolshare/bin/` are never overwritten, validates both `Xray` and `ChinaDNS-NG` (`-t tcp://127.0.0.1#7914`) before modifying `dnsmasq`, and maps **67 router directory entries (63 Asus models + 4 Netgear KoolCenter-ported models)** across 7 hardware targets.

---

## One-Sentence Credential-Safe AI Deployment (Recommended)

Copy and paste one sentence into **Claude Code, Cursor, Codex, or Windsurf** on your computer:

```text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
```

### Direct Router SSH One-Liner

```sh
# 1. Auto-detect router SoC/kernel, verify SHA-256, and install latest clean package
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. Install + import Base64 subscription and start GFWList transparent routing
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://your-subscription-url" --mode gfw

# 3. Config-preserving rollback to an immutable historical version
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.0"

# 4. Verify dual-daemon (Xray + ChinaDNS-NG) health (HEALTHY=1)
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

---

## 7-Platform Direct Offline Packages (Aligned with `data/models.json`)

All packages use the clean `merlinray` module prefix and never tamper with Software Center scripts, passing direct WebUI upload under **Software Center -> Offline Install** without keyword-filter errors.

| Platform | ABI, Kernel & Core Build | Directory Models (`data/models.json`) | Direct Edge Download |
| --- | --- | --- | --- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` · Xray `v26.11.9` | RT-AX86U, RT-AX86U PRO, RT-AX88U, RT-AX88U PRO, GT-AX6000, GT-AX11000, GT-AX11000 PRO, RT-BE86U, RT-BE88U, RT-BE96U, GT-BE98, GT-BE98 PRO, RT-AC86U, GT-AC2900, RT-AX68U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` · Xray `v26.11.9` | TUF-AX3000, TUF-AX3000 V2, TUF-AX5400, RT-AX58U, RT-AX82U, RT-AX56U, RT-AX56U V2, RT-AX57, ZenWiFi XT8, TUF-BE3600, RT-BE58U | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TX-AX6000, TUF-AX4200Q, RT-AX57 Go, ZenWiFi BT8P, GS7 (ROG 魔盒), GS-BE7200X | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TUF-BE6500 | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` · Xray `v26.11.9` | ZenWiFi BD4 | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` · Xray `v26.11.9` | RT-AX89X | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` · Go 1.23 Xray `v25.1.30` | RT-AC68U, RT-AC66U B1, RT-AC88U, RT-AC3100, RT-AC5300, R6300V2 | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* Interactive 67-entry lookup: <https://merlinv2ray.com/en/#models>
* Checksums & release manifest: [`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## What Changed in v1.0.1

1. **Private Binary & Owned-PID Isolation**: Binaries run from `/koolshare/merlinray/bin/` with `/proc/<pid>/cmdline` verification instead of `/koolshare/bin/` or `killall`, preserving third-party plugins cleanly.
2. **Loopback Xray DNS Tunnel + ChinaDNS-NG Liveness Gate**: `chinadns-ng` connects via `-t tcp://127.0.0.1#7914` to Xray's `dokodemo-door` DNS tunnel; `dnsmasq` updates only after both daemons pass startup liveness checks.
3. **Transactional Install, Atomic Subscription Preflight & Retryable Reload**: Failed copies or failed post-upgrade restarts roll back automatically and return non-zero; candidate nodes validate in `/tmp` first, and failed reloads retain retry eligibility on identical subscriptions.
4. **Go 1.23 Kernel ABI Build for Legacy Linux 2.6.36 (`arm`)**: `merlinray_arm.tar.gz` compiles `Xray v25.1.30` under Go 1.23 (`Linux 2.6.32+` supported), while Linux 4.x/5.4 targets ship `Xray v26.11.9`.

---

## Companion Subscription & Self-Hosted Server

* **Managed VLESS Reality Subscription**: **[Just My Socks](https://justmysocks.store)** (IT7 / BandwagonHost CN2 GIA / Hong Kong CMI service with free automatic IP replacement and Base64 VLESS Reality subscriptions).
* **Self-Hosted VPS Server**: **[v2ray.now](https://v2ray.now/)** (sister open-source project [`dohwanyeo/V2Ray`](https://github.com/dohwanyeo/V2Ray) for 1-prompt TLS-camouflaged VPS server deployment).

---

## License

Released under the [GNU General Public License v3.0](LICENSE).
