# MerlinV2Ray v1.0.15: A Clean, Ad-Free V2Ray & Xray Plugin for Asus and Merlin Routers

Tired of router plugins injecting scrolling ad banners into your admin panel, breaking other installed tools on update, or dropping your whole home Wi-Fi offline when a proxy node hiccups? MerlinV2Ray runs with zero panel ads, isolated private directories, and automatic ISP DNS fallback in a compact 6.16 to 7.29 MiB package (>= 15 MiB free JFFS advised) across 7 hardware platforms and 67 router models (63 Asus + 4 Netgear KoolCenter ports).

## 1-Sentence Desktop AI Setup
```text
Install the clean MerlinV2Ray plugin on my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, reuse my local SSH config or open a local terminal prompt so I enter my password privately, and never ask for or echo plaintext passwords in chat.
```

## Router SSH One-Liner
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## All 7 Hardware Packages (Direct Download from version.json)
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 7.29 MiB / 7,643,112 B): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.18 MiB / 7,532,968 B): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 7.29 MiB / 7,643,105 B): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.29 MiB / 7,643,105 B): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.18 MiB / 7,532,973 B): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.18 MiB / 7,532,969 B): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Xray v25.1.30, 6.16 MiB / 6,460,752 B): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Checksums: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Why Router Owners Switch to MerlinV2Ray
- **Zero Admin Panel Ads**: Removes legacy code that pulls remote ad banners into your router dashboard. Zero external HTTP requests on panel load.
- **Never Breaks Other Plugins**: Keeps binaries inside its own private folder instead of overwriting shared Software Center files.
- **Protects Family Wi-Fi from Outages**: Verifies the clean DNS tunnel is alive before switching traffic, and falls back to normal ISP DNS within 2 minutes if a proxy daemon crashes.
- **Runs on 10-Year-Old AC68U & New Wi-Fi 7**: Dedicated legacy build for RT-AC68U and RT-AC88U alongside modern builds for AX86U, GT-AX6000, and BE88U Wi-Fi 7 flagships.
- **Safe Updates with Auto-Restore**: Backs up existing files and node lists before every update so interrupted installs restore cleanly.
- **Tests Subscriptions Before Switching**: Supports VLESS Reality, VMess, and Shadowsocks Base64 feeds, testing fetched updates before swapping.

## Subscription & Self-Hosted Server Options
- **Just My Socks (IT7 / BandwagonHost Official Service)**: Premium CN2 GIA and Hong Kong CMI routes with free automatic IP replacement and VLESS Reality subscriptions (https://justmysocks.store)
- **Self-Hosted Standard VPS Nodes**: Native URI onboarding for standard VLESS Reality, VMess AEAD, and Shadowsocks servers with strict TLS verification

## Frequently Asked Questions
1. **Can I install this on unmodified stock ASUS firmware?** Your router needs Software Center (/koolshare), pre-installed on KoolCenter and KoolShare modified Asuswrt / Merlin builds. Flash the matching modified firmware build first if on factory stock firmware.
2. **Will installing or removing MerlinV2Ray break my other router plugins?** No. MerlinV2Ray uses a dedicated private folder and never overwrites shared Software Center binaries. Keep only one transparent-proxy plugin active at a time.
3. **How much free JFFS storage space should my router have?** Each package is 6.16 to 7.29 MiB; at least 15 MiB of free JFFS space is recommended for temporary update backups.
4. **Will my home internet go down if my proxy node dies or I uninstall?** No. The 2-minute background check automatically restores normal ISP DNS on daemon failure, and stopping or uninstalling cleanly removes all routing rules.

## Troubleshooting & Open-Source Archive
- Model-Specific Router & Protocol Setup Guides (8 Guides): https://merlinv2ray.com/en/guides/
  - [RG-2026-01: Asus TUF Gaming Router Setup Guide: TUF-AX4200Q (mtk) vs TUF-AX3000 / V2 (hnd) vs TUF-BE6500 (ipq64)](https://merlinv2ray.com/en/guides/tuf-xiaoxuanfeng-pro-mtk/)
  - [RG-2026-02: Asus TX-AX6000 & MediaTek Filogic (mtk) Router V2Ray / Xray Offline Setup Guide](https://merlinv2ray.com/en/guides/tx-ax6000-tianxuan/)
  - [RG-2026-03: Asus Wi-Fi 7 (3006.102) Merlin & KoolCenter V2Ray / Xray Setup Guide: RT-BE88U, RT-BE86U & GT-BE98](https://merlinv2ray.com/en/guides/rt-be88u-be86u-wifi7/)
  - [RG-2026-04: Asus RT-AX86U / Pro, RT-AX88U / Pro & GT-AX6000 Asuswrt-Merlin V2Ray / Xray Setup Guide](https://merlinv2ray.com/en/guides/rt-ax86u-ax88u-pro-gt-ax6000/)
  - [RG-2026-05: Classic Router Guide: RT-AC86U (64-bit hnd_v8) vs RT-AC68U, AC88U & R7000 (Linux 2.6.36 Go 1.23 arm)](https://merlinv2ray.com/en/guides/rt-ac86u-ac68u-legacy/)
  - [RG-2026-06: Configuring VLESS Reality & Xray Transparent Proxy on Asuswrt-Merlin & KoolCenter](https://merlinv2ray.com/en/guides/merlin-vless-reality-xray/)
  - [RG-2026-07: Troubleshooting Merlin Router Subscription Sync Failures, DNS Poisoning & Mobile Bypass](https://merlinv2ray.com/en/guides/subscription-fail-dns-fix/)
  - [RG-2026-08: Running Just My Socks on Asuswrt-Merlin & KoolCenter Routers with Automatic IP Sync](https://merlinv2ray.com/en/guides/just-my-socks-merlin-router/)
- Router SSH Troubleshooting Guides: https://merlinv2ray.com/en/research/
- AI Setup Guide: https://merlinv2ray.com/en/ai/
- License & Permanent Archive: GPL-3.0 · Systems Architecture Archive https://dohwanyeo.github.io/MerlinV2Ray/en/ (DOI: https://doi.org/10.5281/zenodo.25817912)
