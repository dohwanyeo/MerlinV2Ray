# RG-2026-02: Asus TX-AX6000 & MediaTek Filogic (mtk) Router V2Ray / Xray Offline Setup Guide

- **Category**: MODEL FAMILY · MEDIATEK FILOGIC
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/tx-ax6000-tianxuan/

Powered by the 12nm quad-core 2.0GHz MediaTek Filogic 830 (MT7986A) with dual 2.5GbE ports and Linux 5.4, the Asus TX-AX6000 runs KoolCenter modified Asuswrt rather than Broadcom Merlin builds and pairs directly with merlinray_mtk.tar.gz.

## Verified Offline Tarballs

- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| MediaTek Router Model | Compatible Firmware | SoC & Linux Kernel | Offline Tarball & SHA-256 Prefix |
| --- | --- | --- | --- |
| TX-AX6000 | KoolCenter Official Mod | MT7986A (Filogic 830) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| TUF-AX4200Q | KoolCenter Official Mod | MT7986A (Filogic 830) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| RT-AX57 Go | KoolCenter Official Mod | MT7981B (Filogic 820) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| ZenWiFi BT8P / GS7 / GS-BE7200X | KoolCenter Official Mod | MT7988 (Filogic 880) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |

## 1. Keeping Stock Asus AiMesh & Wi-Fi Drivers via KoolCenter Official Mod

Unlike risky bootloader mods that replace Asuswrt with third-party OS images, flashing the KoolCenter Official Mod firmware on TX-AX6000 preserves native Asus Wi-Fi drivers, AiMesh, and dual-2.5GbE port management while exposing /koolshare Software Center.

## 2. Offline Software Center Upload or One-Line SSH Delivery

Download merlinray_mtk.tar.gz (7.29 MiB, 7,643,105 B) and upload it directly in Software Center -> Offline Install, or run the RSA-2048 signature-verified SSH installer below:

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

## 3. ARMv8 Crypto Throughput & Dual-2.5G WAN Hook Persistence

Because MediaTek MT7986A and MT7988 expose full ARMv8 hardware AES/GCM and SHA extensions on Linux 5.4 aarch64, Xray v26.11.9 handles high-concurrency VLESS Reality streams at minimal CPU load. On PPPoE reconnects or dual-2.5G WAN transitions, /jffs/scripts/nat-start automatically restores MERLINRAY NAT rules inside a shared transaction lock.

## Frequently Asked Questions

1. **Does TX-AX6000 run Asuswrt-Merlin or KoolCenter Official Mod?** Upstream Asuswrt-Merlin supports Broadcom SoCs only. TX-AX6000 runs KoolCenter Modified Asuswrt firmware, which provides the exact same /koolshare Software Center API for merlinray_mtk.tar.gz.
2. **Can RT-AX57 Go travel routers use the same merlinray_mtk.tar.gz package?** Yes. RT-AX57 Go (MT7981B aarch64 Linux 5.4) shares the exact same mtk ABI and runs cleanly in hotel WISP repeater or wired WAN modes.
3. **Which package matches MT7988 Wi-Fi 7 models like ZenWiFi BT8P or GS7?** MT7988 (Filogic 880) KoolCenter builds also use 64-bit Linux 5.4 mtk userspace and install merlinray_mtk.tar.gz.
