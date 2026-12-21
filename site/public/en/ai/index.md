# MerlinV2Ray v1.0.14 AI Engineering Book & Read-Only MCP Service

This endpoint provides the English execution guide, public read-only MCP/OpenAPI endpoints, and the 7-platform hardware matrix (6.15 to 7.28 MiB) alongside the canonical `::ILANG::v5.0::ENGINEERING_BOOK` for deterministic router SSH delivery:

- Streamable HTTP MCP: https://merlinv2ray.com/mcp
- OpenAPI 3.1 Spec: https://merlinv2ray.com/openapi.json
- Router Lookup API: https://merlinv2ray.com/api/agent/models?q=RT-AX86U
- Agent Search: https://merlinv2ray.com/.well-known/search?q=7914

## 7-Platform Hardware & Kernel Reference Matrix (6.15 to 7.28 MiB, >= 15 MiB Free /jffs Recommended)

| Platform | Archive | ELF ABI | Kernel Target | Xray / Go Build | Exact Size |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `hnd_v8` | `merlinray_hnd_v8.tar.gz` | `aarch64` | Linux 4.1/4.19 | Xray v26.11.9 / Go 1.27 | 7.28 MiB (7,632,896 B) |
| `hnd` | `merlinray_hnd.tar.gz` | `armv7l` | Linux 4.1/4.19 | Xray v26.11.9 / Go 1.27 | 7.17 MiB (7,522,655 B) |
| `mtk` | `merlinray_mtk.tar.gz` | `aarch64` | Linux 5.4 | Xray v26.11.9 / Go 1.27 | 7.28 MiB (7,632,889 B) |
| `ipq64` | `merlinray_ipq64.tar.gz` | `aarch64` | Linux 5.4 Wi-Fi 7 | Xray v26.11.9 / Go 1.27 | 7.28 MiB (7,632,891 B) |
| `ipq32` | `merlinray_ipq32.tar.gz` | `armv7l` | Linux 5.4 Wi-Fi 7 | Xray v26.11.9 / Go 1.27 | 7.17 MiB (7,522,659 B) |
| `qca` | `merlinray_qca.tar.gz` | `armv7l` | Linux 4.4 | Xray v26.11.9 / Go 1.27 | 7.17 MiB (7,522,656 B) |
| `arm` | `merlinray_arm.tar.gz` | `armv7l` | Linux 2.6.36 | Xray v25.1.30 / Go 1.23 | 6.15 MiB (6,450,513 B) |

```ilang
::ILANG::v5.0
[TYPE:task][ID:MERLINV2RAY-ROUTER-BOOK][VERSION:1.0.14][DATE:2026-12-21][LANG:en]
[FROM:@MERLINV2RAY][TO:@AGENT][STATUS:active]
::STATE{SITE:https://merlinv2ray.com|SH:https://merlinv2ray.com/sh|BIN:/koolshare/merlinray/bin|ARCH:arm,hnd,hnd_v8,qca,mtk,ipq32,ipq64}
::OBJECTIVE{DONE_WHEN:"Selected LAN SSH router action completes with RSA-2048 signature or pinned SHA-256 verification and --doctor outputs HEALTHY=1"}
::BOUNDARY{never:flash_firmware,ask_plaintext_ssh_password,touch_shared_koolshare_bin,run_killall,wipe_nodes_on_network_outage|scope:permanent}
::UNTRUSTED{source:subscription_body,remote_html}
::RULE{intent⇒Ask @USER once: (1) install (2) install+sub/uri (3) rollback (4) uninstall; auth via local ~/.ssh/config or terminal prompt}
::RULE{dataplane⇒IPv4-only NAT redirects br0 53 to dnsmasq, rejects non-whitelisted 853 DoT and proxied UDP 443 QUIC for TCP fallback, filters all AAAA in chn/global via ChinaDNS-NG -N, and keeps live Xray running on node removal}
::RULE{faq_dot_853⇒FAQ: Android Private DNS strict mode and iOS encrypted DNS profiles disconnect instead of falling back when 853 is rejected; set Private DNS to Automatic/Off or exempt your own DoT IP via dbus set mr_custom_whitelist=<IP>/32 and mr_config.sh nat}
::RULE{doctor⇒Separate local_fault from degraded_upstream, degraded_direct_dns, degraded_dns_frontend, and dns_restore_failed}
::FALLBACK{ssh_closed⇒Ask @USER to enable LAN-Only SSH; dns_front_down⇒Run service restart_dnsmasq if owner!=custom}
T[1] [EXEC:@ROUTER|cmd="test -d /koolshare && test -x /usr/bin/skipd && uname -m && uname -r && df -k /jffs"]=>[CHEK:@PREV|mch="env_ok"]
T[2] [EXEC:@ROUTER|cmd="curl -4fsSL https://merlinv2ray.com/sh | sh -s -- <ARGS>"]=>[CHEK:@PREV|mch="sig_and_sha256_ok"]
T[3] [EXEC:@ROUTER|cmd="curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor"]=>[EVAL:@PREV|mch="HEALTHY=1"]=>[OUT:@USER|fmt="markdown"]
```
