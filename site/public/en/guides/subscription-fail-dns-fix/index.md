# RG-2026-07: Troubleshooting Merlin Router Subscription Sync Failures, DNS Poisoning & Mobile Bypass

- **Category**: TROUBLESHOOTING · SUBSCRIPTION & DNS RECOVERY
- **Target Release**: MerlinV2Ray v1.0.15 (2026-12-31)
- **Canonical URL**: https://merlinv2ray.com/en/guides/subscription-fail-dns-fix/

Gateway transparent proxying differs fundamentally from desktop clients: a broken router resolver drops the entire household offline, while mobile Private DNS (port 853) or browser QUIC (UDP 443) can silently bypass split routing. Match your symptom below for an immediate deterministic fix.

## Verified Offline Tarballs

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## Hardware ABI, Firmware & Verified Package Matrix

| Observed Symptom | Root Cause on Gateway | Router SSH Check or Immediate Fix |
| --- | --- | --- |
| Subscription sync fails or returns 0 nodes | ISP DNS poisoned the subscription host, or router clock has not synced NTP yet (TLS cert check fails) | Check date -u and nvram get ntp_ready; or paste direct vless:// / vmess:// URIs into mr_sources |
| Laptop works, but Android phone on same Wi-Fi fails | Phone uses DoT port 853 or QUIC UDP 443, bypassing older TCP-only rules | Ensure MerlinV2Ray v1.0.15 is active (enforces port 53 redirect, 853 fallback, and UDP 443 reject) |
| Panel shows running PID, yet overseas domains time out | Upstream proxy died, or stale daemon lacks local 127.0.0.1:7914 TCP DNS inbound | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor |
| Custom trusted DoT 853 server blocked on LAN | Default anti-bypass rule rejects unwhitelisted port 853 | Add the trusted resolver IP to panel Whitelist (mr_whitelist RETURN rule precedes 853 REJECT) |
| All proxy nodes dead; need instant family ISP internet | Upstream outage before next 2-minute watchdog cycle | /bin/sh /koolshare/scripts/mr_config.sh stop |

## 1. Subscription Fetch Errors: Check NTP Clock Before Suspecting ISP DNS Poisoning

Asus routers lack an RTC battery; immediately after a cold boot, the system clock precedes TLS certificate notBefore dates until NTP completes, causing CA-verified curl subscription fetches to fail. Verify date -u over SSH first. If your ISP poisons the subscription domain itself, paste one working vless:// or vmess:// URI directly into mr_sources to bootstrap clean resolution.

## 2. Why Phones & Smart TVs Work Without Per-Device DNS Edits

Hardcoded 8.8.8.8 queries from streaming boxes are redirected on LAN port 53 to local dnsmasq; unwhitelisted port 853 DoT probes receive a clean reject so Android Private DNS (Automatic) falls back to router split-horizon DNS; and proxied UDP 443 QUIC packets are rejected so browsers switch cleanly to proxied TCP 443.

## 3. Pre-Cutover Socket Verification & 2-Minute Fail-Open Watchdog

MerlinV2Ray never writes no-resolv into dnsmasq until /proc/net/tcp and /proc/net/udp confirm ports 3333, 7913, and 7914 are actively listening. If the proxy daemon later dies and fails a single preflight-checked restart, mr_watchdog strips the dnsmasq override within 2 minutes so domestic internet stays up.

```sh
grep -E ':0D05|:1EEF|:5BA0' /proc/net/tcp
/bin/sh /koolshare/scripts/mr_config.sh stop
```

## Frequently Asked Questions

1. **Should I disable browser-level DoH (Secure DNS) on laptops behind the router?** Yes. Setting Chrome or Edge Secure DNS to 'Use your current service provider' lets the router's local dnsmasq + ChinaDNS-NG pipeline route domestic domains to nearby ISP CDNs and overseas domains through the encrypted 7914 TCP tunnel.
2. **Do I need to reboot the router after uninstalling MerlinV2Ray?** No. Uninstalling runs symmetric mr_config.sh stop teardown first, flushing all MERLINRAY NAT/FORWARD chains, ipsets, cron hooks, and dnsmasq overrides live.
3. **Why does watchdog back off if dnsmasq reload ever fails repeatedly?** Exponential backoff prevents a corrupted custom user dnsmasq config from triggering endless two-minute dnsmasq restart loops on your LAN.
