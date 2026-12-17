# TR-2026-01: Split-Horizon Anti-Poisoning DNS Architecture over Local TCP Proxy Tunnels on Embedded Linux Gateways

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311961](https://doi.org/10.5281/zenodo.25311961) (Concept DOI: 10.5281/zenodo.25311960)
- **PDF (17044 bytes, MD5 4ffb0fdc23640fc7214a9daf41ea43df)**: https://merlinv2ray.com/en/research/split-horizon-dns-tcp-tunnel/paper.pdf
- **License**: CC BY 4.0

## Abstract

Consumer Linux gateways running transparent TCP redirection frequently suffer from forged UDP DNS replies and silent resolution blackholes when upstream DNS daemons exit or configuration schemas drift across firmware upgrades. This technical note specifies and evaluates the split-horizon DNS architecture implemented in MerlinV2Ray v1.0.2 for Asuswrt-Merlin and KoolCenter routers. Because ChinaDNS-NG v2023.10.28 rejects SOCKS5 upstream URIs in its address parser, MerlinV2Ray binds ChinaDNS-NG on 127.0.0.1:7913 (UDP) and forwards trusted queries over TCP (RFC 7766) to a local Xray dokodemo-door listener on 127.0.0.1:7914, which multiplexes DNS frames through the active encrypted outbound tunnel. To prevent upgrade-induced blackholes where legacy configurations lack port 7914 or dnsmasq retains no-resolv after a daemon crash, v1.0.2 introduces automatic schema migration, SHA-256 loaded-configuration reconciliation (mr_loaded_cfg_hash), and a two-minute cron watchdog that tears down no-resolv upon persistent failure to preserve direct LAN resolution.

**Keywords**: Split-Horizon DNS, DNS over TCP, RFC 7766, ChinaDNS-NG, Xray-core, Asuswrt-Merlin, Fail-Open Watchdog, Embedded Linux Gateway

## 1. Problem Statement and Residential Gateway DNS Failure Modes

Empirical censorship measurements show that unencrypted UDP DNS queries traversing residential ISPs are subject to in-path packet injection returning forged A and AAAA records within milliseconds (Jones et al., 2016; Al-Dujaily & Al-Musawi, 2026). On embedded home routers with 256 to 1024 MiB RAM, running full HTTPS recursive resolvers often introduces excessive memory pressure or TLS bootstrap circularity.

A second, purely engineering failure class arises inside router proxy plugins themselves. First, passing an unsupported socks5:// URI to ChinaDNS-NG causes immediate exit-code-1 termination; if the control script ignores this exit and still writes no-resolv into dnsmasq, the entire LAN loses DNS resolution. Second, when upgrading from an earlier release whose xray.json lacked the local 127.0.0.1:7914 DNS tunnel inbound, preserving the old configuration leaves ChinaDNS-NG forwarding queries into a closed TCP socket while naive PID liveness checks falsely report a healthy system.

## 2. Loopback TCP Tunnel Contract and Schema Reconciliation Invariants

MerlinV2Ray v1.0.2 enforces four invariants before activating dnsmasq redirection. Invariant I1 (Schema Completeness): mr_verify_xray_schema validates that /koolshare/merlinray/xray.json defines tproxy-redir (port 3333), local-socks (port 23456), dns-tunnel (127.0.0.1:7914), and an explicit field routing rule binding inboundTag dns-tunnel to outboundTag proxy. Legacy v1.0.0 configurations containing only standard tags are automatically rebuilt from nodes.tsv during installation and before process launch; unrecognized hand-edited tags are preserved in xray.json.pre_v102.bak and startup aborts safely.

Invariant I2 (Socket Readiness): When running ELF binaries, start_processes polls /proc/net/tcp and /proc/net/udp (with netstat fallback) to confirm TCP LISTEN state (0x0A) on ports 3333, 23456, and 7914 alongside UDP socket binding on port 7913 prior to touching dnsmasq.

Invariant I3 (Loaded Hash Parity): Upon verified startup, the SHA-256 digest of xray.json is persisted in DBus key mr_loaded_cfg_hash and cleared on teardown. Subscription sync (mr_sub.sh) triggers a hot reload whenever mr_applied_hash differs from nodes.tsv OR mr_loaded_cfg_hash differs from the disk xray.json digest, eliminating stale-daemon drift even when the subscription payload itself is unchanged.

Invariant I4 (Fail-Open Maintenance Separation): Data-plane teardown (flushing MERLINRAY NAT rules and removing dnsmasq no-resolv) is decoupled from maintenance cron registration. If a hot reload fails or a daemon crashes post-start, the two-minute watchdog (mr_config.sh watchdog) strips no-resolv and restarts dnsmasq to restore ISP DNS while retaining mr_sub_sync and mr_watchdog schedules for unattended self-healing.

## 3. Verification Scope and Explicit Non-Claims

What is verified: In CI Gate 3, all seven packaged architectures (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64) execute their real packaged ChinaDNS-NG and Xray ELF binaries under QEMU user-mode emulation against a local TCP/UDP DNS harness, resolving A queries sent to UDP 127.0.0.1:7913 across TCP 127.0.0.1:7914 to deterministic test record 192.0.2.111. In CI Gate 4, real published v1.0.0 and v1.0.1 release archives undergo live migration, delayed daemon crash, and cron recovery tests under BusyBox ash.

What is not claimed: User-mode QEMU tests do not exercise proprietary Broadcom Runner/FlowCache, Qualcomm NSS, or MediaTek HWNAT kernel hardware offload paths, nor do they measure live cross-border ISP latency.

## Table 1. Three-Mode DNS Delegation and Failure-Recovery Behavior in MerlinV2Ray v1.0.2

| Mode | dnsmasq Policy | ChinaDNS-NG Policy (:7913) | Trusted Path (:7914) | Crash Fail-Safe |
| --- | --- | --- | --- | --- |
| gfw | Domain server=/.../127.0.0.1#7913 + ipset | -g gfwlist.txt -d chn -N | TCP -> Xray -> 8.8.8.8:53 | Non-listed domains stay on WAN DNS |
| chn | no-resolv + server=127.0.0.1#7913 | -4 mr_chnroute -g gfwlist.txt -N | TCP -> Xray -> 8.8.8.8:53 | Watchdog strips no-resolv in <=2m |
| global | no-resolv + server=127.0.0.1#7913 | -g gfwlist.txt -d gfw -N | TCP -> Xray -> 8.8.8.8:53 | Watchdog strips no-resolv in <=2m |

## Defined Terms & Wikidata Grounding

- **MR-TERM-DNS-TUNNEL (Local UDP-to-TCP Split-Horizon DNS Tunnel)** [Q8767](https://www.wikidata.org/entity/Q8767): A two-stage router loopback pipeline where dnsmasq delegates queries to ChinaDNS-NG on UDP 127.0.0.1:7913 and trusted queries traverse TCP 127.0.0.1:7914 into Xray dokodemo-door outbound routing.
- **MR-TERM-NAT-REDIRECT (IPSet-Gated Transparent NAT TCP Redirection)** [Q11182](https://www.wikidata.org/entity/Q11182): Netfilter PREROUTING packet redirection steering non-whitelisted TCP destination addresses matched by mr_gfwlist or mr_chnroute sets into local port 3333.

## Verified References

1. Mockapetris, P.V. (1987). **Domain names - implementation and specification**. *RFC Editor*. https://doi.org/10.17487/RFC1035
2. Dickinson, J., Dickinson, S., Bellis, R., Mankin, A., Wessels, D. (2016). **DNS Transport over TCP - Implementation Requirements**. *RFC Editor*. https://doi.org/10.17487/RFC7766
3. Hu, Z., Zhu, L., Heidemann, J., Mankin, A., Wessels, D., Hoffman, P. (2016). **Specification for DNS over Transport Layer Security (TLS)**. *RFC Editor*. https://doi.org/10.17487/RFC7858
4. Hoffman, P., McManus, P. (2018). **DNS Queries over HTTPS (DoH)**. *RFC Editor*. https://doi.org/10.17487/RFC8484
5. Leech, M., Ganis, M., Lee, Y., Kuris, R., Koblas, D., Jones, L. (1996). **SOCKS Protocol Version 5**. *RFC Editor*. https://doi.org/10.17487/RFC1928
6. Srisuresh, P., Egevang, K. (2001). **Traditional IP Network Address Translator (Traditional NAT)**. *RFC Editor*. https://doi.org/10.17487/RFC3022
7. Jones, Ben, Feamster, Nick, Paxson, Vern, Weaver, Nicholas, Allman, Mark (2016). **Detecting DNS Root Manipulation**. *Lecture Notes in Computer Science*. https://doi.org/10.1007/978-3-319-30505-9_21
8. Al-Dujaily, Ameer, Al-Musawi, Bahaa (2026). **Measuring network-level internet censorship: DNS and IP-based filtering across Iraqi residential ISPs**. *Computers & Security*. https://doi.org/10.1016/j.cose.2026.104956
9. Sundaresan, Srikanth, de Donato, Walter, Feamster, Nick, Teixeira, Renata, Crawford, Sam, Pescapè, Antonio (2012). **Measuring home broadband performance**. *Communications of the ACM*. https://doi.org/10.1145/2366316.2366337
10. Frolov, Sergey, Wustrow, Eric (2019). **The use of TLS in Censorship Circumvention**. *Proceedings 2019 Network and Distributed System Security Symposium*. https://doi.org/10.14722/ndss.2019.23511
