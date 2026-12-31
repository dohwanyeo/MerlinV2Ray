# RG-2026-04: Asus RT-AX86U / Pro, RT-AX88U / Pro & GT-AX6000 Asuswrt-Merlin V2Ray / Xray Setup Guide

- **Category**: MODEL FAMILY · BROADCOM WI-FI 6 FLAGSHIPS
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/rt-ax86u-ax88u-pro-gt-ax6000/

RT-AX86U, RT-AX86U Pro, RT-AX88U / Pro, and GT-AX6000 form the largest installed base of Asuswrt-Merlin routers worldwide. Below is the exact 64-bit hnd_v8 vs 32-bit hnd / qca package map, 15MB JFFS guidance for compact boards, and VLESS Reality setup workflow.

## Verified Offline Tarballs

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_qca.tar.gz` (7.18 MiB / 7,532,969 B, Xray v26.11.9, SHA-256 `74dbbdb7ea45138e388a76c79f309c35e863d142c10e0ddbf632fe827cb4bba0`): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Wi-Fi 6 Router Model | Firmware | SoC & Userspace ABI | Offline Tarball (v1.0.15) |
| --- | --- | --- | --- |
| RT-AX86U / RT-AX88U / GT-AX11000 | KoolCenter Merlin / Mod | BCM4908 · aarch64 (64-bit) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX86U PRO / RT-AX88U PRO / GT-AX6000 | KoolCenter Merlin / Mod | BCM4912 · aarch64 (64-bit) · Linux 4.19 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX86S / RT-AX68U / RT-AX92U | KoolCenter Merlin / Mod | BCM4906 · aarch64 (64-bit) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX82U / V2, RT-AX58U / V2, ZenWiFi XT8 | KoolCenter Merlin / Mod | BCM6750 / 6755 / 6756 · armv7l (32-bit) | merlinray_hnd.tar.gz (7.18 MiB) |
| RT-AX56U V2 / RT-AX57 (15MB JFFS) | KoolCenter Mod (15MB JFFS) | BCM6755 / 6756 · armv7l (32-bit) | merlinray_hnd.tar.gz (7.18 MiB) |
| RT-AX89X (Dual 10G) | KoolCenter Mod | Qualcomm IPQ8074 · armv7l · Linux 4.4 | merlinray_qca.tar.gz (7.18 MiB) |

## 1. Unified hnd_v8 Deployment Across BCM4906, BCM4908, and BCM4912

Every 64-bit Broadcom HND Wi-Fi 6 model (RT-AX86U, RT-AX86U PRO, RT-AX86S, RT-AX88U, RT-AX88U PRO, GT-AX6000, GT-AX11000 / PRO, ZenWiFi Pro XT12 / ET12, and Netgear RAX80 Merlin port) uses merlinray_hnd_v8.tar.gz (7.29 MiB). Upload it in Software Center -> Offline Install while ensuring any other transparent-proxy plugin is turned off.

## 2. Special Cases: 32-Bit AX82U/AX58U, 15MB JFFS AX56U V2, and Qualcomm RT-AX89X

RT-AX82U, RT-AX58U, and ZenWiFi XT8 run 32-bit armv7l userspace and require merlinray_hnd.tar.gz (7.18 MiB). On 15MB-JFFS boards (RT-AX56U V2 and RT-AX57), fresh installs fit directly, while clean uninstall-then-reinstall is advised during future upgrades if free /jffs drops below 15 MiB. Dual-10G RT-AX89X (IPQ8074, 32-bit ABI on Linux 4.4) uses merlinray_qca.tar.gz (7.18 MiB).

## 3. Live Socket & Dual-Path Connectivity Verification

Verify both local 7913/7914 DNS tunnel sockets and live domestic/proxied HTTP 204 latency over SSH:

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
/bin/sh /koolshare/scripts/mr_status.sh probe check_net
```

## Frequently Asked Questions

1. **Can I upload merlinray_hnd_v8.tar.gz on upstream English Asuswrt-Merlin without Software Center?** MerlinV2Ray integrates with the /koolshare Software Center WebUI and skipd service included in KoolCenter / KoolShare Merlin builds. Flash the matching Software Center-enabled Merlin build for WebUI installation.
2. **Do RT-AX86U (BCM4908) and RT-AX86U Pro (BCM4912) use the exact same tarball?** Yes. Both run 64-bit aarch64 HND userspace and share merlinray_hnd_v8.tar.gz.
3. **Does scheduled PPPoE WAN reconnect drop transparent proxy rules?** No. The /jffs/scripts/nat-start hook automatically reconciles and reapplies MERLINRAY iptables rules inside a transaction lock after every WAN reconnect.
