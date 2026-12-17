# MerlinV2Ray v1.0.2: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

Zero router-panel scrolling ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS tunnel reconciliation, a 2-minute fail-open watchdog, Go 1.23 Linux 2.6.36 kernel ABI support on arm, and 6.11 to 7.24 MiB packages (>= 15 MiB free /jffs recommended) across 7 platforms and 67 router directory entries (63 Asus + 4 Netgear KoolCenter ports).

## One-Sentence Credential-Safe Desktop AI Prompt
```text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
```

## Router SSH One-Liner
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 7-Platform Direct Downloads (Generated from version.json)
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 7.24 MiB / 7,586,554 B): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.13 MiB / 7,478,385 B): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 7.24 MiB / 7,586,544 B): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.24 MiB / 7,586,554 B): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.13 MiB / 7,478,384 B): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.13 MiB / 7,478,382 B): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Xray v25.1.30, 6.11 MiB / 6,409,264 B): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Manifest: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Router SSH Field Runbooks & Zenodo DOIs
- FG-2026-01: Field Runbook: Diagnosing Split-Horizon 7913/7914 Router DNS & Fail-Open Recovery (https://merlinv2ray.com/en/research/split-horizon-dns-tcp-tunnel/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311961
- FG-2026-02: Field Runbook: Matching the Exact Offline Tarball Across 67 Router Models (https://merlinv2ray.com/en/research/kernel-abi-hardware-compatibility-matrix/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311963
- FG-2026-03: Field Runbook: JFFS Flash Budgeting, Plugin Coexistence & Config-Safe Rollback (https://merlinv2ray.com/en/research/transactional-jffs-upgrade-isolation/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311966
- FG-2026-04: Field Runbook: VLESS Reality Subscription Preflight & Transparent Routing Modes (https://merlinv2ray.com/en/research/reality-tls-transparent-gateway-verification/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311968

## Ecosystem
- Managed VLESS/Reality Subscription (Just My Socks): https://justmysocks.store
- Self-Hosted VPS Server Setup (Sister Project): https://v2ray.now/
