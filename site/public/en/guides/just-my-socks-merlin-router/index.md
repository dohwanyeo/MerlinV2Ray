# RG-2026-08: Running Just My Socks on Asuswrt-Merlin & KoolCenter Routers with Automatic IP Sync

- **Category**: SUBSCRIPTION GUIDE · JUST MY SOCKS ON MERLIN
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/just-my-socks-merlin-router/

For households wanting CN2 GIA / Hong Kong CMI carrier routes on their main Asus router without maintaining a Linux VPS or trusting ephemeral resellers, BandwagonHost's official Just My Socks service pairs cleanly with MerlinV2Ray's scheduled atomic subscription sync.

## Verified Offline Tarballs

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Plan Tier (Specs at justmysocks.store) | Carrier Backhaul | Recommended Router Mode | Best Household Fit |
| --- | --- | --- | --- |
| LA 500 / LA 1000 (Los Angeles) | China Telecom CN2 GIA + premium return | GFWList On-Demand (--mode gfw) | Best everyday value for 4K streaming, research, and whole-home Wi-Fi |
| Tokyo / HK CMI+CTG | Low-latency Hong Kong CMI & Tokyo CN2 GIA | GFWList or Mainland Bypass (--mode chn) | Low-RTT remote work, video calls, and developer workflows |
| HK CN2 GIA / IPLC | Flagship ultra-low-jitter Hong Kong routes | GFWList On-Demand (conserves metered quota) | Latency-critical business setups with strict domestic traffic bypass |

## 1. Import the Subscription URL So Automatic IP Rotation Works Hands-Free

Copy the full HTTPS Subscription link from your Just My Socks service portal (plan comparisons available at justmysocks.store) rather than hardcoding a single raw IPv4 URI. Paste it into MerlinV2Ray's mr_sources box and click Sync so all multi-pop endpoints (including VLESS Reality and VMess nodes) populate automatically.

## 2. Enable Scheduled Sync & Use GFWList Mode to Protect Monthly Bandwidth

Keep scheduled subscription sync enabled so mr_sub_sync tracks any backend IP rotation unattended. On a household main router serving smart TVs and game consoles, always run GFWList (--mode gfw) rather than Global mode so domestic 4K video streams and OS updates bypass the proxy and consume zero metered Just My Socks quota.

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub 'https://your-jms-subscription-url' --mode gfw
```

## Frequently Asked Questions

1. **Does running Just My Socks on a Merlin router count as one device?** Yes. All LAN phones, laptops, and streaming boxes multiplex through the router's single Xray client instance rather than opening separate per-device sessions.
2. **What if my ISP blocks the primary subscription domain?** Switch to the alternate mirror subscription domain provided in your Just My Socks client area, or paste the decoded domain-based vless:// / vmess:// URIs directly into mr_sources.
3. **Which routing mode saves the most bandwidth on 500GB plans?** GFWList mode (--mode gfw) routes only gfwlist-matched overseas domains through Xray while keeping 100% of domestic streaming and downloads direct.
