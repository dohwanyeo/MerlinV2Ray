# RG-2026-05: Classic Router Guide: RT-AC86U (64-bit hnd_v8) vs RT-AC68U, AC88U & R7000 (Linux 2.6.36 Go 1.23 arm)

- **Category**: MODEL FAMILY · CLASSIC AC86U & LINUX 2.6.36 ARM
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/rt-ac86u-ac68u-legacy/

Thousands of RT-AC68U, RT-AC86U, RT-AC88U, and Netgear R7000 routers remain in active service, yet generic Go 1.24+ proxy binaries immediately crash on BCM4708/4709 boards with 'FATAL: kernel too old'. Here is how MerlinV2Ray keeps Linux 2.6.36 boards running VLESS Reality safely alongside 64-bit RT-AC86U.

## Verified Offline Tarballs

- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Classic Router Model | Firmware Generation | SoC & Linux Kernel | Required Tarball (v1.0.15) |
| --- | --- | --- | --- |
| RT-AC86U / GT-AC2900 | KoolShare Merlin 384 / 386 / Mod | BCM4906 · aarch64 (64-bit HND) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB · Xray v26.11.9) |
| GT-AC5300 | KoolShare Official Mod 386 | BCM4908 · aarch64 (64-bit HND) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB · Xray v26.11.9) |
| RT-AC68U / RT-AC66U B1 | KoolShare Merlin 384 / 386 | BCM4708 · armv7l (32-bit) · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |
| RT-AC88U / RT-AC3100 / RT-AC5300 | KoolShare Merlin 384 / 386 | BCM4709 · armv7l (32-bit) · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |
| Netgear R7000 / R6300V2 | KoolShare Merlin 384 / 386 Port | BCM4709 / 4708 · armv7l · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |

## 1. Solving 'FATAL: kernel too old' on Linux 2.6.36 Boards (AC68U / AC88U / R7000)

Go 1.24 dropped support for Linux kernels older than 3.2, breaking generic Xray builds on Broadcom SDK6 boards (BCM4708/4709 fixed at Linux 2.6.36.4). MerlinV2Ray compiles merlinray_arm.tar.gz (6.16 MiB, 6,460,752 B) under a dedicated Go 1.23.6 toolchain with Xray v25.1.30 (full VLESS-XTLS-Reality & uTLS support) and verifies execution under QEMU user-mode emulation in CI Gate 3.

## 2. RT-AC86U & GT-AC5300 Are 64-Bit HND (Not Legacy ARM)

Despite the AC-era model name, RT-AC86U, GT-AC2900, and GT-AC5300 run 64-bit aarch64 Linux 4.1 on BCM4906/BCM4908 and take the modern merlinray_hnd_v8.tar.gz (7.29 MiB) archive.

## 3. Freeing /jffs Headroom on 64MB NAND Flash Boards

Check available /jffs blocks and clear stale rotated syslogs before running the auto-detecting installer:

```sh
df -Pk /jffs
rm -f /tmp/*.tar.gz /jffs/syslog.log-1 2>/dev/null
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## Frequently Asked Questions

1. **Does Xray v25.1.30 in merlinray_arm.tar.gz support VLESS Reality?** Yes. Xray v25.1.30 fully supports VLESS-XTLS-Reality, uTLS browser fingerprints (fp=chrome), VMess AEAD, and Shadowsocks while retaining Linux 2.6.36 kernel compatibility.
2. **Does this work on older 380-series Merlin firmware?** Upgrade 380 firmware to a 384 or 386 KoolShare Merlin build first so /koolshare Software Center 1.5 and skipd are available.
3. **Why should RT-AC68U use GFWList mode instead of Global mode?** Dual-core 800MHz BCM4708 lacks AES hardware instructions; GFWList mode keeps 100% of domestic video and download traffic on direct hardware NAT so only matched overseas domains consume CPU cycles.
