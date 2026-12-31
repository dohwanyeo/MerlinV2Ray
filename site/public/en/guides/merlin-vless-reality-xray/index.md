# RG-2026-06: Configuring VLESS Reality & Xray Transparent Proxy on Asuswrt-Merlin & KoolCenter

- **Category**: PROTOCOL SETUP · VLESS REALITY & XRAY
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/merlin-vless-reality-xray/

MerlinV2Ray v1.0.15 replaces cluttered multi-tab legacy forms with a zero-ad dashboard and a single unified input box (mr_sources) that accepts Base64 HTTPS subscriptions, raw vless:// / vmess:// / ss:// URIs, and outbound JSON blocks with atomic xray run -test validation.

## Verified Offline Tarballs

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Supported Input Type | Unified mr_sources Example | Automatic Parser Checks | Safety Enforcement |
| --- | --- | --- | --- |
| HTTPS Base64 Subscription | https://example-sub.com/api/v1/client/subscribe?token=... | CA-verified curl fetch + line-by-line URI parsing | Keeps active live node untouched if feed fails |
| VLESS-XTLS-Reality URI | vless://uuid@ip:443?security=reality&pbk=...&sid=...&sni=...#HK | Maps pbk, sid, sni, flow, and uTLS fp (defaults to chrome) | Rejected during staged xray run -test if malformed |
| VMess AEAD / WS + TLS | vmess://eyJhZGQiOi... | Auto-selects vnext or Xray 26.12+ flat outbound schema | Strictly rejects allowInsecure=1/true MITM-prone nodes |
| Raw Outbound JSON | {"protocol":"vless","settings":...} | Extracts single outbound object or outbounds[] array | Must pass xray run -test before atomic mv commit |

## 1. Single Unified Paste Box (mr_sources) with Strict TLS Safety

Paste HTTPS Base64 subscription URLs, individual vless:// / vmess:// / ss:// URIs, or client outbound JSON objects together in the single multi-line mr_sources box (one per line). Every entry passes through POSIX awk extraction, insecure-TLS rejection (blocking allowInsecure=1), and staged xray run -test verification before touching your active node list.

## 2. Choosing Between GFWList, Mainland Bypass (chn), and Global Modes

GFWList mode (default) proxies only gfwlist-matched domains via the 7913/7914 DNS tunnel and mr_gfwlist ipset, keeping domestic traffic 100% direct and saving bandwidth. Mainland Bypass (chn) routes all non-RFC1918 TCP traffic outside mainland chnroute CIDRs through Xray, ideal for developers browsing thousands of unindexed global domains.

## 3. Headless SSH Onboarding One-Liners

Configure subscriptions or raw VLESS Reality URIs headlessly over LAN SSH:

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub 'https://your-feed-url' --mode gfw
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --uri 'vless://uuid@server:443?security=reality&sni=www.microsoft.com&fp=chrome&pbk=PUBKEY&sid=SHORTID&type=tcp&flow=xtls-rprx-vision#Reality'
```

## Frequently Asked Questions

1. **Which proxy protocols are natively supported?** MerlinV2Ray ships official Xray-core supporting VLESS (including XTLS-Reality and WebSocket+TLS), VMess AEAD, and Shadowsocks (including AEAD / 2022 ciphers) within a compact 6.16 to 7.29 MiB archive.
2. **Why was a node filtered out during subscription sync?** Nodes explicitly setting allowInsecure=1 or true are rejected by design to prevent trivial TLS man-in-the-middle interception on your home gateway.
3. **What happens if my subscription URL goes down during a scheduled cron refresh?** Staged sync aborts cleanly without mutating nodes.tsv or restarting Xray, preserving your active working connection.
