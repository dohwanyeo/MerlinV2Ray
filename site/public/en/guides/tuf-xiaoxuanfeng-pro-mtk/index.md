# RG-2026-01: Asus TUF Gaming Router Setup Guide: TUF-AX4200Q (mtk) vs TUF-AX3000 / V2 (hnd) vs TUF-BE6500 (ipq64)

- **Category**: MODEL FAMILY · ASUS TUF GAMING
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/tuf-xiaoxuanfeng-pro-mtk/

The Asus TUF Gaming router lineup spans three incompatible SoC families: MediaTek Filogic 64-bit, Broadcom 32-bit armv7l userspace, and Qualcomm 64-bit Wi-Fi 7. Use the exact hardware table below to pick the right offline tarball and verify transparent routing on first upload.

## Verified Offline Tarballs

- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_ipq64.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `215fb688999c807ada76e12e9235feaa09f799d32559d3b6797698182f24f18f`): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Exact Router Model | Firmware Environment | SoC & Userspace ABI | Required Tarball (v1.0.15) |
| --- | --- | --- | --- |
| TUF-AX4200Q | KoolCenter Modified Asuswrt | MT7986A · aarch64 (64-bit) · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB, 7,643,105 B) |
| TUF-AX3000 / V2 | KoolCenter Merlin / Official Mod | BCM6750 / BCM6756 · armv7l (32-bit) · Linux 4.1/4.19 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-AX5400 | KoolCenter Merlin / Official Mod | BCM6750 · armv7l (32-bit) · Linux 4.1 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-BE3600 | KoolCenter 3006.102 Wi-Fi 7 | BCM6764L · armv7l (32-bit) · Linux 4.19 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-BE6500 | KoolCenter 3006.102 Wi-Fi 7 | IPQ5322 · aarch64 (64-bit) · Linux 5.4 | merlinray_ipq64.tar.gz (7.29 MiB, 7,643,105 B) |

## 1. Why Asus TUF Routers Split Across Three Incompatible Binary Targets

Uploading a generic 64-bit Broadcom hnd_v8 package onto an Asus TUF router is the single most common cause of installation failure. TUF-AX3000, TUF-AX3000 V2, TUF-AX5400, and the Wi-Fi 7 TUF-BE3600 all ship with a 32-bit armv7l userspace on Broadcom SoCs and require merlinray_hnd.tar.gz.

By contrast, the dual-2.5G TUF-AX4200Q runs a 64-bit aarch64 Linux 5.4 build on MediaTek Filogic 830 (MT7986A) requiring merlinray_mtk.tar.gz, while TUF-BE6500 runs 64-bit Qualcomm IPQ5322 Linux 5.4 requiring merlinray_ipq64.tar.gz.

```sh
uname -m && uname -r && nvram get productid
# Or let the POSIX installer detect sc-endpoint and verify SHA-256 automatically:
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 2. Software Center Prerequisite & Zero-Hack Offline Upload

Factory stock Asus firmware does not include Software Center (/koolshare). Flash the matching KoolCenter modified Asuswrt or Merlin build for your exact TUF model first, and verify Enable JFFS custom scripts is active under Administration -> System.

Because merlinray_*.tar.gz uses a compliant module identifier, Software Center -> Offline Install accepts the archive directly without editing system filter scripts. Wait for the XU6J03M6 completion marker, refresh the dashboard, and paste your subscription URL or VLESS Reality URI into the unified sources box.

## 3. Keeping Gigabit Domestic Speeds with GFWList & Hardware Acceleration

MerlinV2Ray intercepts only matched ipset TCP flows (mr_gfwlist or non-chnroute destinations) into local port 3333 while leaving domestic LAN-to-WAN traffic on the native kernel fastpath, preserving full gigabit ISP throughput on both MediaTek HWNAT and Broadcom Flow Cache boards.

## Frequently Asked Questions

1. **Why does merlinray_hnd_v8.tar.gz fail to start on TUF-AX3000 or TUF-AX3000 V2?** Broadcom BCM6750 and BCM6756 firmware builds compile userspace as 32-bit armv7l even on modern kernels. Install the 32-bit merlinray_hnd.tar.gz archive instead.
2. **How much free /jffs space do TUF routers need before uploading?** The TUF packages are 7.18 MiB to 7.29 MiB. Leaving at least 15 MiB of free /jffs space ensures pre-upgrade SHA-256 snapshot backups complete cleanly.
3. **Does transparent proxying disable hardware NAT for domestic traffic?** No. Only connections matching mr_gfwlist or non-mainland CIDR sets are redirected to local port 3333; domestic TCP/UDP traffic stays on the direct kernel forwarding path.
