# MerlinV2Ray v1.0.14 AI 自动部署工程书与只读 MCP 接口

复制一句脱敏指令交给桌面 AI（Claude Code / Cursor / Codex / WorkBuddy），复用本机 SSH 凭据自动完成路由器架构识别、SHA-256 校验、7914 隧道验活或历史版本回退。

- Streamable HTTP MCP: https://merlinv2ray.com/mcp
- OpenAPI 3.1 规范: https://merlinv2ray.com/openapi.json
- 机型查询接口: https://merlinv2ray.com/api/agent/models?q=RT-AX86U
- 搜索接口: https://merlinv2ray.com/.well-known/search?q=7914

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
