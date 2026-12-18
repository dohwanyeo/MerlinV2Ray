# FG-2026-04: Field Runbook: VLESS Reality Subscription Preflight & Transparent Routing Modes

- **Target Release**: MerlinV2Ray v1.0.2
- **Underlying Zenodo DOI**: [TR-2026-04 (10.5281/zenodo.25311968)](https://dohwanyeo.github.io/MerlinV2Ray/en/research/reality-tls-transparent-gateway-verification/)
- **English Original PDF**: https://merlinv2ray.com/en/research/reality-tls-transparent-gateway-verification/paper.pdf (14247 B, MD5 061c2fd73b2abc77a4b8f3de19c238cb)

MerlinV2Ray parses Base64 subscriptions and vless://, vmess://, and ss:// URIs with a zero-dependency POSIX awk pipeline and validates every candidate config via xray run -test before atomic commit, keeping your live tunnel intact if an upstream feed returns malformed data.

## Router SSH Diagnostic & Action Matrix

| Routing Mode | CLI Flag | Traffic & DNS Behavior | Recommended Household Scenario |
| --- | --- | --- | --- |
| GFWList On-Demand | --mode gfw | Only domains matching gfwlist resolve via 7914 TCP tunnel and enter ipset proxy | Best default for home LANs: domestic apps stay 100% direct at full ISP speed |
| Mainland Bypass | --mode chn | All non-RFC1918 TCP traffic outside chnroute mainland CIDR blocks routes via Xray | Ideal for developers and teams accessing thousands of long-tail global domains |
| Global Proxy | --mode global | All LAN TCP and DNS (except private subnets and proxy server IP) route through Xray | Short-term testing or region-locked media verification |

## Step 1: Onboarding Managed Base64 Feeds or Self-Hosted VLESS Reality URIs

Paste either a standard Base64 subscription URL (such as Just My Socks VLESS Reality feeds with automatic IP rotation) or single vless://, vmess://, and ss:// URIs from your own self-hosted VPS into the MerlinV2Ray panel, or pass --sub over SSH.

The built-in awk parser maps security=reality, pbk, sid, sni, flow, and uTLS fp parameters (defaulting cleanly to chrome) without manual JSON editing.

## Step 2: Inspecting Atomic Preflight & Dual-Path Connectivity Probes

Whenever a subscription feed returns truncated data or an invalid public key, /koolshare/merlinray/bin/xray run -test -c rejects the staged .xray_new.$$.json candidate on the same filesystem and leaves your active tunnel running.

Run /bin/sh /koolshare/scripts/mr_status.sh probe check_net over SSH at any time to verify owned daemon PIDs alongside live domestic-direct and proxied HTTP 204 connectivity.
