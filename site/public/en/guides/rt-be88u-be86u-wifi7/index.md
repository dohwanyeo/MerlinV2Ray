# RG-2026-03: Asus Wi-Fi 7 (3006.102) Merlin & KoolCenter V2Ray / Xray Setup Guide: RT-BE88U, RT-BE86U & GT-BE98

- **Category**: MODEL FAMILY · WI-FI 7 (3006.102)
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/rt-be88u-be86u-wifi7/

Asus Wi-Fi 7 routers run the new 3006.102 firmware branch with MLO and SDN Guest Network Pro, while splitting across five distinct CPU/ABI targets. Use this guide to pick the verified v1.0.15 archive for your exact Wi-Fi 7 board and avoid 386/388 legacy plugin incompatibilities.

## Verified Offline Tarballs

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_ipq64.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `215fb688999c807ada76e12e9235feaa09f799d32559d3b6797698182f24f18f`): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- `merlinray_ipq32.tar.gz` (7.18 MiB / 7,532,973 B, Xray v26.11.9, SHA-256 `95bb91708ea2efc5060f1a3eeeefff53dbf0ec605307e0851d5094e360c3c1f0`): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Wi-Fi 7 Router Model | 3006.102 Firmware | SoC & Userspace ABI | Offline Tarball (v1.0.15) |
| --- | --- | --- | --- |
| RT-BE88U / RT-BE86U / RT-BE96U | KoolCenter Merlin 3006.102 | BCM4916 · aarch64 (64-bit) · Linux 4.19 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| GT-BE98 / GT-BE98 PRO / ZenWiFi BQ16 | Official Mod / Merlin 3006.102 | BCM4916 · aarch64 (64-bit) · Linux 4.19 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-BE92U / RT-BE58 GO | KoolCenter Merlin 3006.102 | BCM6765 / BCM6764 · aarch64 (64-bit) · Linux 4.19 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-BE58U / TUF-BE3600 | KoolCenter Mod 3006.102 | BCM6764L · armv7l (32-bit) · Linux 4.19 | merlinray_hnd.tar.gz (7.18 MiB) |
| TUF-BE6500 | KoolCenter Mod 3006.102 | IPQ5322 · aarch64 (64-bit) · Linux 5.4 | merlinray_ipq64.tar.gz (7.29 MiB) |
| ZenWiFi BD4 | KoolCenter Mod 3006.102 | IPQ5312 · armv7l (32-bit) · Linux 5.4 | merlinray_ipq32.tar.gz (7.18 MiB) |

## 1. Native 3006.102 Software Center Skin Compatibility & tmpfs Runtime State

Asuswrt-Merlin 3006.102 updates the WebUI skin architecture across ROG, TUF, and classic themes. MerlinV2Ray implements the single-line sc_skin contract verified by CI Gate 1 and writes live probe telemetry strictly to tmpfs (/tmp) rather than spamming skipd DBus or NAND flash.

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 2. Wi-Fi 7 Mobile Clients: QUIC UDP 443 Fallback & Port 53/853 DNS Enforcement

Modern phones connected over Wi-Fi 7 MLO aggressively use QUIC (UDP 443) and Android Private DNS (TCP/UDP 853), bypassing naive TCP-only transparent proxies. MerlinV2Ray rejects UDP 443 for proxied ipset destinations so browsers fall back instantly to proxied TCP 443, redirects stray LAN port 53 queries to local dnsmasq, and blocks unwhitelisted port 853 bypasses.

## 3. Watch the BCM6764L vs BCM6764 & IPQ5312 vs IPQ5322 Split

While flagship BCM4916 boards (RT-BE88U, RT-BE86U, GT-BE98) and RT-BE58 GO use 64-bit merlinray_hnd_v8.tar.gz, entry BCM6764L boards (RT-BE58U, TUF-BE3600) run 32-bit merlinray_hnd.tar.gz, and ZenWiFi BD4 (IPQ5312) runs 32-bit merlinray_ipq32.tar.gz.

## Frequently Asked Questions

1. **Which tarball fits RT-BE88U, RT-BE86U, and GT-BE98 on 3006.102?** All three run 64-bit aarch64 userspace on Broadcom BCM4916 and use merlinray_hnd_v8.tar.gz (7.29 MiB).
2. **Do RT-BE58U and RT-BE58 GO use the same package?** No. RT-BE58 GO runs 64-bit hnd_v8, whereas RT-BE58U (BCM6764L) runs 32-bit armv7l userspace and requires merlinray_hnd.tar.gz.
3. **Why do Android phones on Wi-Fi 7 work immediately without turning off Private DNS manually?** When Private DNS is set to Automatic, blocking outbound port 853 (except mr_whitelist entries) instructs Android to fall back cleanly to the router's split-horizon dnsmasq resolver.
