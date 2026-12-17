# MerlinV2Ray v1.0.2: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

Zero router-panel scrolling ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS tunnel reconciliation, a 2-minute fail-open watchdog, Go 1.23 Linux 2.6.36 kernel ABI support on arm, and 6.11 to 7.23 MiB packages (>= 15 MiB free /jffs recommended) across 7 platforms and 67 router directory entries (63 Asus + 4 Netgear KoolCenter ports).

## One-Sentence Credential-Safe Desktop AI Prompt
```text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
```

## Router SSH One-Liner
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 7-Platform Direct Downloads
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30, 6.11 MiB): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Manifest: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Systems Technical Reports (Zenodo DOIs)
- TR-2026-01: Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels on Embedded Linux Gateways (https://doi.org/10.5281/zenodo.25311961)
- TR-2026-02: Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Asuswrt-Merlin and KoolCenter Router Models (https://doi.org/10.5281/zenodo.25311963)
- TR-2026-03: Transactional Flash Upgrades, Private Namespace Isolation, and Fail-Safe Rollback on JFFS2 Router Storage (https://doi.org/10.5281/zenodo.25311966)
- TR-2026-04: VLESS-XTLS-Reality Client Fingerprinting and Automated Five-Gate Verification for Transparent Gateways (https://doi.org/10.5281/zenodo.25311968)

## Ecosystem
- Managed VLESS/Reality Subscription (Just My Socks): https://justmysocks.store
- Self-Hosted VPS Server Setup (Sister Project): https://v2ray.now/
