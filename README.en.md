<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-en-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-en-light.svg">
  <img alt="MerlinV2Ray Clean Zero-Ad Transparent Proxy Architecture for Asuswrt-Merlin" src=".github/assets/hero-en-light.svg" width="100%">
</picture>

<br>

[![Official Website](https://img.shields.io/badge/WEBSITE-MERLINV2RAY.COM-111827?style=for-the-badge&logo=cloudflare&logoColor=white)](https://merlinv2ray.com/en/)
[![Research Archive](https://img.shields.io/badge/RESEARCH%20%26%20DOIS-ZENODO%20ARCHIVE-3546DF?style=for-the-badge&logo=zenodo&logoColor=white)](https://dohwanyeo.github.io/MerlinV2Ray/en/)
[![Software DOI](https://img.shields.io/badge/DOI-10.5281%2Fzenodo.25817912-0284C7?style=for-the-badge)](https://doi.org/10.5281/zenodo.25817912)
[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=for-the-badge&label=RELEASE&color=1D4ED8&logo=github&logoColor=white)](https://github.com/dohwanyeo/MerlinV2Ray/releases/latest)
[![CI Gate](https://img.shields.io/github/actions/workflow/status/dohwanyeo/MerlinV2Ray/ci-release.yml?branch=main&style=for-the-badge&label=CI%205%20GATES&logo=githubactions&logoColor=white)](https://github.com/dohwanyeo/MerlinV2Ray/actions/workflows/ci-release.yml)
[![Xray Core](https://img.shields.io/badge/XRAY%20CORE-V26.11%20%2F%20GO%201.23-0369A1?style=for-the-badge&logo=linux&logoColor=white)](#01-7-platform-direct-offline-packages)
[![Private Bin](https://img.shields.io/badge/ISOLATION-PRIVATE%20BIN-047857?style=for-the-badge&logo=gnu-bash&logoColor=white)](#02-three-guard-isolation--anti-blackhole-architecture)
[![Zero Ads](https://img.shields.io/badge/PANEL-ZERO%20REMOTE%20ADS-0F172A?style=for-the-badge)](#02-three-guard-isolation--anti-blackhole-architecture)
[![License: GPL-3.0](https://img.shields.io/badge/LICENSE-GPL--3.0-334155?style=for-the-badge)](LICENSE)

<p>
  <a href="README.md"><strong>简体中文文档</strong></a> · <strong>English</strong> · <a href="https://merlinv2ray.com/en/"><strong>🌐 Official Website &amp; 67-Model Matcher (merlinv2ray.com) ↗</strong></a> · <a href="https://dohwanyeo.github.io/MerlinV2Ray/en/"><strong>📚 Systems Research &amp; Zenodo DOI Archive ↗</strong></a>
</p>

<p>
  <a href="#one-sentence-credential-safe-ai-deployment">⚡ 1-Sentence AI Setup</a> ·
  <a href="#00-quick-0-to-3-step-checklist">🧭 0-to-3 Checklist</a> ·
  <a href="#01-7-platform-direct-offline-packages">📦 7-Platform Packages</a> ·
  <a href="#02-three-guard-isolation--anti-blackhole-architecture">🛡️ Isolation Architecture</a> ·
  <a href="#03-subscriptions--self-hosted-vps-server">🌐 Subscriptions &amp; VPS</a> ·
  <a href="#04-cli-operations--troubleshooting-faq">❓ FAQ</a>
</p>

</div>

---

# MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers (v1.0.15)

Why do so many community transparent-proxy plugins for Asuswrt-Merlin and KoolCenter routers inject scrolling promotion banners into your router admin UI, break coexisting Software Center plugins on install or uninstall, or show a green "Running" badge while silently blackholing LAN DNS?

**MerlinV2Ray (`v1.0.15`)** is engineered from the ground up as a clean, deterministic router package for Asuswrt-Merlin and KoolCenter modified firmware (with `/koolshare` Software Center): **zero remote panel ads or external Gist HTML fetches, strict `/koolshare/merlinray/bin/` binary and owned-PID isolation, socket-verified Xray `7914` + `ChinaDNS-NG` TCP DNS tunnel reconciliation with a 2-minute fail-open watchdog, and compact `6.16 ~ 7.29 MiB` offline archives** covering **7 hardware platforms and 67 router directory entries (63 Asus models + 4 Netgear KoolCenter-ported models)** from legacy Linux `2.6.36` (`RT-AC68U`) up to Wi-Fi 7 (`GT-BE98 PRO`, `TUF-BE6500`), backed by **4 Zenodo DOI-archived systems technical reports**.

---

## One-Sentence Credential-Safe AI Deployment

No need to look up your router SoC architecture or paste SSH passwords into an AI chat window. Copy and send this single prompt to **Claude Code, Cursor, Codex, or Windsurf** on your computer:

```text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
```

### Direct Router SSH One-Liner

```sh
# 1. Auto-detect router SoC/kernel, verify SHA-256, and install latest clean package
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. Install + import Base64 subscription and start GFWList transparent routing
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://your-subscription-url" --mode gfw

# 3. Config-preserving rollback to a historical version
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.1"

# 4. Run deterministic dual-daemon, socket, & 7914 config-parity diagnostics (HEALTHY=1)
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

> [!IMPORTANT]
> **Two Router Prerequisites Before Installing**:
> 1. Your router runs Asuswrt-Merlin or KoolCenter modified firmware with **Software Center (`/koolshare`)** and at least **`15 MiB`** free `/jffs` space (`6.16 ~ 7.29 MiB` tarball plus backup snapshot headroom).
> 2. For 1-line SSH or desktop AI installation, set **Administration -> System -> Enable SSH** to **`LAN Only`**. Prefer WebUI upload? Download your matching `.tar.gz` below and upload it directly in **Software Center -> Offline Install**.

---

## 00. Quick 0-to-3 Step Checklist

| Step | What You Do | What MerlinV2Ray Executes Under the Hood |
| :---: | :--- | :--- |
| **Step 0** | Confirm Software Center is active on your router and optionally set `SSH` to `LAN Only` | Keeps all management traffic strictly inside your local LAN |
| **Step 1** | Run the 1-sentence AI prompt / SSH one-liner, or upload `.tar.gz` in **Offline Install** | Verifies SoC, kernel ABI, and free JFFS space; installs binaries privately into `/koolshare/merlinray/bin/` |
| **Step 2** | Open **MerlinV2Ray** in Software Center and paste your Base64 subscription (or `vless://`, `vmess://`, `ss://` links) | Generates candidate config in `/tmp` and passes `xray run -test` preflight before replacing `nodes.tsv` |
| **Step 3** | Choose routing mode (`GFWList`, `Mainland Bypass`, or `Global`) and click **Save & Start** | Verifies both `Xray` and `ChinaDNS-NG` owned PIDs are alive before switching `dnsmasq` and `iptables` |

---

## 01. 7-Platform Direct Offline Packages

All packages use the clean `merlinray` module prefix and never tamper with Software Center system scripts, passing direct WebUI upload under **Software Center -> Offline Install** on the first try without keyword-block errors.

| Platform | ABI, Kernel & Core Build | Directory Models (`data/models.json`) | Direct Edge Download |
| :--- | :--- | :--- | :--- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` · Xray `v26.11.9` | RT-AX86U, RT-AX86U PRO, RT-AX88U, RT-AX88U PRO, GT-AX6000, GT-AX11000, GT-AX11000 PRO, RT-BE86U, RT-BE88U, RT-BE96U, GT-BE98, GT-BE98 PRO, RT-AC86U, GT-AC2900, RT-AX68U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` · Xray `v26.11.9` | TUF-AX3000, TUF-AX3000 V2, TUF-AX5400, RT-AX58U, RT-AX82U, RT-AX56U, RT-AX56U V2, RT-AX57, ZenWiFi XT8, TUF-BE3600, RT-BE58U | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TX-AX6000, TUF-AX4200Q, RT-AX57 Go, ZenWiFi BT8P, GS7 (ROG 魔盒), GS-BE7200X | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TUF-BE6500 | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` · Xray `v26.11.9` | ZenWiFi BD4 | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` · Xray `v26.11.9` | RT-AX89X | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` · Go 1.23 Xray `v25.1.30` | RT-AC68U, RT-AC66U B1, RT-AC88U, RT-AC3100, RT-AC5300, R6300V2 | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* **Interactive 67-Entry Router Model Matcher**: <https://merlinv2ray.com/en/#models>
* **Checksums & Versioned Release Manifest**: [`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`md5sum.txt`](https://merlinv2ray.com/dl/latest/md5sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## 02. Three-Guard Isolation & Anti-Blackhole Architecture

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/arch-en-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/arch-en-light.svg">
  <img alt="MerlinV2Ray Three-Guard Isolation & Dual-Daemon DNS Gate Architecture" src=".github/assets/arch-en-light.svg" width="100%">
</picture>
</div>

<br>

| Engineering Dimension | Legacy Third-Party Router Plugins | MerlinV2Ray v1.0.15 Clean Isolation |
| :--- | :--- | :--- |
| **Admin UI Integrity** | Loads remote Gist scripts and unescaped HTML banners inside authenticated router admin pages | `Module_merlinray.asp` makes **0 external HTTP requests, shows 0 ad banners, and sends 0 telemetry** (enforced by CI Gate 5) |
| **Plugin Coexistence** | Overwrites `/koolshare/bin/xray` and calls `killall`, breaking other installed router tools | Isolates binaries inside `/koolshare/merlinray/bin/` and manages daemons strictly via owned PID files + `/proc/<pid>/cmdline` |
| **Anti-Blackhole DNS Gate** | Writes `no-resolv` into `dnsmasq` without checking whether DNS split-routing actually started | Routes `ChinaDNS-NG` (`-t tcp://127.0.0.1#7914`) through Xray's loopback DNS tunnel with process-bound receipt checks, single-shot `no-resolv` revocation, and exponential reload backoff up to 30 minutes |
| **IPv4 Data-Plane & QUIC/DNS Guard** | Redirects only TCP without LAN DNS interception, letting hardcoded resolvers, QUIC, or dual-stack AAAA answers bypass split-routing | Operates an IPv4-only transparent data plane: redirects LAN `br0` `UDP/TCP 53` to local `dnsmasq`, rejects forwarded `853 (DoT)` and proxied `UDP 443 (QUIC)` to force clean TCP fallback, and suppresses `AAAA` records via `ChinaDNS-NG -N` across `chn` and `global` modes |
| **Legacy Linux 2.6.36 ABI** | Ships Go 1.24+ binaries (requiring Linux `>= 3.2`) that crash on `RT-AC68U` 384/386 routers | Compiles `merlinray_arm.tar.gz` with **Go 1.23 (`Xray v25.1.30`, Linux `2.6.32+`)** and modern 4.x/5.4 targets with **`Xray v26.11.9`** |
| **Signed Updates & Keep-Alive Sync** | Fetches unsigned manifests and kills live tunnels whenever a subscription removes the selected row | Verifies deterministic `RSA-2048` OpenSSL signatures (`version.json.sig` and `sha256sum.txt.sig`) before `SHA-256` checks, and keeps active Xray connections running while flagging `reselect_required=1` if a synced subscription drops the active node |

---

## 03. Subscriptions & Self-Hosted VPS Server

MerlinV2Ray is a clean router-side client and works with any standard `VLESS Reality`, `VMess`, or `Shadowsocks` subscription or your own VPS:

* **Managed VLESS Reality Subscription**: **[Just My Socks](https://justmysocks.store)** (IT7 / BandwagonHost official CN2 GIA & Hong Kong CMI service with free automatic IP replacement and standard Base64 `VLESS Reality` subscriptions).
* **Self-Hosted Standard VPS Nodes**: Paste any standard `vless://` (`XTLS-Reality`), `vmess://` (`AEAD + WebSocket + TLS`), or `ss://` URI from your own VPS directly into the panel with strict TLS verification and atomic preflight checks.

### Systems Technical Reports & Zenodo DOI Archive (`dohwanyeo.github.io/MerlinV2Ray`)

All core engineering invariants are published as citable technical notes authored by `Yeo, Dohwan` under CC BY 4.0 and anchored to 20 verified RFC and systems DOIs (see [`CITATION.cff`](CITATION.cff)):

| Report | Title | Zenodo DOI | Artifacts |
| :--- | :--- | :--- | :--- |
| **`TR-2026-01`** | Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels on Embedded Linux Gateways | [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/en/research/split-horizon-dns-tcp-tunnel/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/en/research/split-horizon-dns-tcp-tunnel/paper.pdf) |
| **`TR-2026-02`** | Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Asuswrt-Merlin and KoolCenter Router Models | [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/en/research/kernel-abi-hardware-compatibility-matrix/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/en/research/kernel-abi-hardware-compatibility-matrix/paper.pdf) |
| **`TR-2026-03`** | Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback on JFFS2 Router Storage | [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/en/research/transactional-jffs-upgrade-isolation/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/en/research/transactional-jffs-upgrade-isolation/paper.pdf) |
| **`TR-2026-04`** | VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification for Transparent Gateways | [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/en/research/reality-tls-transparent-gateway-verification/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/en/research/reality-tls-transparent-gateway-verification/paper.pdf) |

* **[Systems Research Archive & 20-DOI Master Bibliography](https://dohwanyeo.github.io/MerlinV2Ray/en/)**
* **[English Agent Delivery Guide & Canonical `::ILANG::v5.0::ENGINEERING_BOOK` (`BOOK.md` v1.0.15)](https://dohwanyeo.github.io/MerlinV2Ray/en/ai/)**
* **[Public Read-Only Streamable HTTP MCP Server (`merlinv2ray.com/mcp`)](https://merlinv2ray.com/en/ai/)**: Exposes `merlinv2ray_match_router`, `merlinv2ray_package_manifest`, and `merlinv2ray_search_docs` for AI coding agents to verify 67 router models and `v1.0.15` `SHA-256` package manifests (Software DOI: [`10.5281/zenodo.25817912`](https://doi.org/10.5281/zenodo.25817912), Concept DOI: [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)).

---

## 04. CLI Operations & Troubleshooting FAQ

| Router SSH Command | Description |
| :--- | :--- |
| `curl -4fsSL https://merlinv2ray.com/sh \| sh -s -- --doctor` | Prints detected platform, free JFFS KB, private binary check, `XRAY_PID`, `CDNS_PID`, config preflight, and `HEALTHY=1` |
| `/bin/sh /koolshare/scripts/mr_status.sh probe check_net` | Returns live dual-PID JSON telemetry plus domestic and proxied outbound HTTP 204 checks |
| `/bin/sh /koolshare/scripts/mr_sub.sh sync` | Fetches subscription, validates candidate config via `/tmp` `xray run -test`, and reloads atomically |
| `/bin/sh /koolshare/scripts/mr_config.sh stop` | Flushes `MERLINRAY` NAT chain, stops owned daemons, and restores ISP direct DNS |
| `curl -4fsSL https://merlinv2ray.com/sh \| sh -s -- --rollback 1.0.0` | Rolls back binaries to an immutable historical version while keeping node configurations intact |

<details>
<summary><strong>1. Why does MerlinV2Ray pass Software Center Offline Install without "illegal keyword" errors?</strong></summary>
<br>

KoolCenter's `ks_tar_install.sh` blocks specific legacy package names. MerlinV2Ray uses the clean `merlinray_<platform>.tar.gz` module identifier and standard Software Center lifecycle hooks without modifying firmware installer scripts.

</details>

<details>
<summary><strong>2. Does `merlinray_arm.tar.gz` really work on legacy Linux 2.6.36 routers like RT-AC68U and RT-AC88U?</strong></summary>
<br>

Yes. Because Go 1.24+ dropped Linux 2.6 kernel compatibility, our CI pipeline builds `merlinray_arm.tar.gz` specifically with **Go 1.23 and `XTLS/Xray-core v25.1.30`** (supporting Linux `2.6.32+` with full `VLESS Reality`, `VMess`, and `Shadowsocks` support) and tests every packaged ELF binary under `qemu-arm-static`.

</details>

<details>
<summary><strong>3. Will installing or uninstalling MerlinV2Ray break other plugins on my router?</strong></summary>
<br>

No. All binaries live inside `/koolshare/merlinray/bin/`, zero files in `/koolshare/bin/` are touched, and zero `killall` calls exist anywhere in the codebase.

</details>

<details>
<summary><strong>4. What if my router `/jffs` partition only has a few megabytes of free flash left?</strong></summary>
<br>

<!-- FAQ4_DIST_SIZE_START -->
MerlinV2Ray offline packages range from `6.16 ~ 7.29 MiB` across all 7 platforms, and the installer performs a dynamic pre-flight JFFS headroom check before modifying files. Because transactional upgrades stage a verified backup snapshot before atomic replacement, keeping at least `15 MiB` of free `/jffs` space is recommended. On older routers with tight flash partitions, uninstall unused large plugins in Software Center before installing.
<!-- FAQ4_DIST_SIZE_END -->

</details>

<details>
<summary><strong>5. Why are IPv6 `AAAA` DNS answers suppressed in `chn` and `global` modes, and how are QUIC and custom DNS handled?</strong></summary>
<br>

MerlinV2Ray implements an IPv4-only transparent data plane (`iptables -t nat` and `filter`). Passing bare `-N` to `ChinaDNS-NG` suppresses all `AAAA` DNS responses in `chn` and `global` modes (and listed domains in `gfw` mode) so dual-stack LAN clients do not bypass the IPv4 proxy tunnel over direct IPv6. On `br0`, inbound LAN `UDP/TCP 53` traffic is redirected to local `dnsmasq`, while non-whitelisted forwarded `853 (DoT)` and proxied `UDP 443 (QUIC)` packets are rejected in `MERLINRAY_FWD` so browsers immediately fall back to proxied IPv4 `TCP 443`. Clients configured with application-level encrypted `DoH` or hardcoded external IPv6 sockets are not intercepted by IPv4 `iptables` and should disable browser-level Secure DNS to follow router split-routing.

</details>

<details>
<summary><strong>6. Why do Android Private DNS strict mode and iOS encrypted DNS profiles lose connectivity, and how can I whitelist my own DoT server?</strong></summary>
<br>

To stop clients from bypassing router split-horizon DNS and `mr_gfwlist` ipset population, `MERLINRAY_FWD` rejects forwarded `TCP/UDP 853 (DoT)` traffic after checking `mr_whitelist` destination `RETURN` rules. Devices in opportunistic/automatic DoT mode immediately fall back to router-managed port `53`, whereas Android "Private DNS" explicit-hostname strict mode and iOS encrypted DoT configuration profiles refuse fallback by design and fail closed (no DNS resolution). To restore connectivity on such devices, either set Android Private DNS to Automatic/Off (or remove the iOS DoT profile), or add your own trusted DoT server IPv4 address to the persistent router whitelist over SSH:

```sh
dbus set mr_custom_whitelist="YOUR_DOT_SERVER_IP/32"
/bin/sh /koolshare/scripts/mr_config.sh nat
```

(Multiple IPs or CIDRs may be comma-separated; for temporary session testing you can also run `ipset add mr_whitelist YOUR_DOT_SERVER_IP/32 -exist`.)

</details>

---

## Privacy & Zero Default Telemetry

Zero background telemetry by default. An opt-in 8-field sanitized error-code prompt is offered only when an interactive SSH TTY installer session aborts (default `N`, permanently disabled via `--no-report` or `MV2R_NO_REPORT=1`). See [docs/PRIVACY.md](docs/PRIVACY.md).

---

Encountered an issue or have an unlisted router model? Submit sanitized `--doctor` output via the [Structured Issue & Hardware Form](https://github.com/dohwanyeo/MerlinV2Ray/issues/new/choose).

---

## License

Released under the [GNU General Public License v3.0](LICENSE).
