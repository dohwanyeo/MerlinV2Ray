# FG-2026-02: Field Runbook: Matching the Exact Offline Tarball Across 67 Router Models

- **Target Release**: MerlinV2Ray v1.0.2
- **Underlying Zenodo DOI**: [TR-2026-02 (10.5281/zenodo.25311963)](https://dohwanyeo.github.io/MerlinV2Ray/en/research/kernel-abi-hardware-compatibility-matrix/)
- **English Original PDF**: https://merlinv2ray.com/en/research/kernel-abi-hardware-compatibility-matrix/paper.pdf (15542 B, MD5 66f973c9518dc11a77149882e252c904)

Router firmware SDKs split across 32-bit and 64-bit userspace (for example TUF-AX3000 and RT-AX58U use 32-bit hnd while RT-AX86U and RT-AC86U use 64-bit hnd_v8), and Linux 2.6.36 boards require the Go 1.23 arm build. Verify your exact target in seconds below.

## Router SSH Diagnostic & Action Matrix

| Archive Filename | Userspace ABI & Kernel | v1.0.14 Size (Exact Bytes) | Representative Models |
| --- | --- | --- | --- |
| merlinray_hnd_v8.tar.gz | aarch64 (64-bit) · Linux 4.1 / 4.19 | 7.27 MiB (7,620,414 B) | RT-AX86U / PRO, RT-AX88U / PRO, GT-AX6000, RT-AC86U, RT-BE88U, GT-BE98 |
| merlinray_hnd.tar.gz | armv7l (32-bit) · Linux 4.1 / 4.19 | 7.16 MiB (7,510,499 B) | TUF-AX3000 / V2, TUF-AX5400, RT-AX58U, RT-AX82U, RT-AX56U, RT-BE58U |
| merlinray_mtk.tar.gz | aarch64 (64-bit) · Linux 5.4 | 7.27 MiB (7,620,404 B) | TX-AX6000, TUF-AX4200Q, RT-AX57 Go, ZenWiFi BT8P, GS7 |
| merlinray_ipq64.tar.gz | aarch64 (64-bit) · Linux 5.4 Wi-Fi 7 | 7.27 MiB (7,620,404 B) | TUF-BE6500 |
| merlinray_ipq32.tar.gz | armv7l (32-bit) · Linux 5.4 Wi-Fi 7 | 7.16 MiB (7,510,503 B) | ZenWiFi BD4 |
| merlinray_qca.tar.gz | armv7l (32-bit) · Linux 4.4 | 7.16 MiB (7,510,500 B) | RT-AX89X |
| merlinray_arm.tar.gz | armv7l (32-bit) · Linux 2.6.36 (Go 1.23) | 6.14 MiB (6,438,140 B) | RT-AC68U, RT-AC88U, RT-AC5300, R6300V2, R7000 |

## Step 1: Three-Command Router SSH Hardware & Userspace Check

Run uname -m && uname -r && nvram get productid over router SSH. An aarch64 output maps to 64-bit tarballs (hnd_v8, mtk, ipq64); armv7l with kernel 2.6.36.4 maps exclusively to merlinray_arm.tar.gz; armv7l with kernel 4.1 or 4.19 maps to merlinray_hnd.tar.gz.

Alternatively, run curl -4fsSL https://merlinv2ray.com/sh | sh to let the installer query sc-endpoint, uname, and version.json SHA-256 digests automatically.

## Step 2: Avoiding the 32-Bit HND Userspace & RT-AC68U Kernel Traps

Models on Broadcom BCM6750/6755/6756 (such as TUF-AX3000, RT-AX58U, and RT-BE58U) run a 32-bit armv7l userspace firmware build and require merlinray_hnd.tar.gz (7.16 MiB), whereas 64-bit aarch64 HND models (such as RT-AX86U, GT-AX6000, and RT-AC86U) use merlinray_hnd_v8.tar.gz (7.27 MiB).

Legacy BCM4708/4709 models (RT-AC68U, RT-AC88U, Netgear R7000 KoolCenter port) run Linux 2.6.36.4 and require merlinray_arm.tar.gz (6.14 MiB, Go 1.23 Xray v25.1.30).
