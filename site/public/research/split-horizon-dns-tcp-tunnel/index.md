# TR-2026-01: 嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311961](https://doi.org/10.5281/zenodo.25311961) (Concept DOI: 10.5281/zenodo.25311960)
- **PDF (17044 bytes, MD5 4ffb0fdc23640fc7214a9daf41ea43df)**: https://merlinv2ray.com/research/split-horizon-dns-tcp-tunnel/paper.pdf
- **License**: CC BY 4.0

## 摘要

运行透明 TCP 重定向的家用嵌入式 Linux 网关常面临两类稳定性风险：明文 UDP DNS 抢答污染，以及跨版本升级或守护进程异常退出引发的全局断网黑洞。本技术报告形式化定义了 MerlinV2Ray v1.0.2 在华硕梅林与 KoolCenter 路由器上的分域防污染 DNS 架构。针对 ChinaDNS-NG v2023.10.28 地址解析器不接受 socks5:// 上游语法的源码约束，系统在 127.0.0.1:7913 监听本地分流请求，将受保护域名的查询按 RFC 7766 标准经本地 TCP 转发至 Xray 的 127.0.0.1:7914 dokodemo-door 隧道入站，再强制路由至加密代理出站。为彻底消除旧版升级缺失 7914 端口或进程崩溃后遗留 no-resolv 造成的解析失联，v1.0.2 引入了配置结构自动迁移、运行态已加载配置 SHA-256 摘要对账（mr_loaded_cfg_hash）与每 2 分钟定时巡检机制，在持续故障时自动撤下 no-resolv 以恢复局域网原厂直连解析。

**Keywords**: Split-Horizon DNS, DNS over TCP, RFC 7766, ChinaDNS-NG, Xray-core, Asuswrt-Merlin, Fail-Open Watchdog, Embedded Linux Gateway

## 1. 问题定义与家用网关 DNS 典型失效模型

网络测量研究表明，穿过宽带运营商链路的明文 UDP DNS 查询极易遭遇旁路抢答注入，在数毫秒内收到伪造的 A 或 AAAA 记录（Jones 等，2016；Al-Dujaily 与 Al-Musawi，2026）。而在内存仅 256 至 1024 MiB 的家用嵌入式路由器上，额外部署重型 DoH 递归守护进程往往带来显著内存开销与证书引导死锁。

第二类高频故障源于路由器插件自身的状态失步。其一，若控制脚本向 ChinaDNS-NG 传入其解析器不支持的 socks5:// 参数，进程会立即以状态码 1 退出；一旦脚本忽略退出码并照常向 dnsmasq 写入 no-resolv，整网设备将瞬间断网。其二，从早期不含 127.0.0.1:7914 入站的旧配置原位升级时，若沿用磁盘旧 xray.json 而不做结构迁移与已加载摘要核对，ChinaDNS-NG 的可信查询将全部撞向关闭的 TCP 端口，而单纯检查进程 PID 的体检逻辑会给出伪健康结论。

## 2. 本地 TCP 隧道契约与运行态配置摘要对账不变量

MerlinV2Ray v1.0.2 在改写 dnsmasq 转发前强制执行四条系统不变量。不变量 I1（配置结构完备性）：mr_verify_xray_schema 校验磁盘 xray.json 必须同时包含 3333 透明重定向、23456 本地 SOCKS5、127.0.0.1:7914 dns-tunnel 入站以及将 dns-tunnel 强制绑定至 proxy 出站的路由规则。仅含标准标签的历史旧配置会在安装期与启动前由 nodes.tsv 自动无感重建；含未知手工自定义标签的配置则自动备份至 xray.json.pre_v102.bak 并安全中止启动。

不变量 I2（内核套接字就绪核验）：运行真实 ELF 二进制时，启动器直接读取 /proc/net/tcp 与 /proc/net/udp 十六进制套接字表，确认 TCP 3333、23456、7914 均进入 0A（LISTEN）态且 UDP 7913 完成绑定后，才允许切换系统 DNS。

不变量 I3（已加载配置摘要一致性）：双进程通过端口验活后，系统将当前磁盘 xray.json 的 SHA-256 写入 mr_loaded_cfg_hash（停机时立即清除）。订阅同步在比对节点表摘要的同时强制核对 mr_loaded_cfg_hash，即便订阅内容未变，只要运行中进程加载的旧配置与磁盘不一致就立即触发热重载。

不变量 I4（数据面卸载与自愈任务解耦）：数据面清理（撤销 NAT 规则与移除 no-resolv）与维护定时任务解耦。热重载失败或启动后进程意外崩溃时，每 2 分钟运行的巡检任务（mr_config.sh watchdog）若单次自愈失败，会立即撤除 no-resolv 并重启 dnsmasq 恢复宽带直连解析，同时保留定时同步与巡检钩子等待上游恢复后自动重连。

## 3. 实测验证边界与非主张声明

已验证范围：在 CI 第三道门禁中，全部 7 个平台离线包内的真实 ChinaDNS-NG 与 Xray ELF 二进制均在 QEMU 用户态下完成双进程联调，实测向 UDP 127.0.0.1:7913 发起域名 A 记录查询并经 TCP 127.0.0.1:7914 Xray 隧道成功返回权威测试记录 192.0.2.111；在第四道门禁中，使用真实已发布的 v1.0.0 与 v1.0.1 历史归档包在 BusyBox ash 下跑通在线迁移、启动后进程强杀与定时自愈测试。

非主张声明：QEMU 用户态与命名空间沙箱测试不涵盖博通 Runner/FlowCache、高通 NSS 或联发科 HWNAT 专有硬件加速内核模块的数据包旁路行为，亦不主张特定跨境运营商线路的实网延迟指标。

## 表 1. MerlinV2Ray v1.0.2 三种分流模式下的 DNS 委派路径与故障回退行为对照

| 分流模式 | dnsmasq 策略 | ChinaDNS-NG 策略 (:7913) | 可信上游路径 (:7914) | 进程崩溃保护 |
| --- | --- | --- | --- | --- |
| gfw (智能分流) | 仅列表域名指 127.0.0.1#7913 并写 ipset | -g gfwlist.txt -d chn -N | TCP 进 Xray 代理查 8.8.8.8:53 | 列表外国内域名始终直走原厂 WAN DNS |
| chn (大陆白名单) | no-resolv 全局接管至 127.0.0.1#7913 | -4 mr_chnroute -g gfwlist.txt -N | TCP 进 Xray 代理查 8.8.8.8:53 | Watchdog 2 分钟内撤除 no-resolv 恢复直连 |
| global (全局代理) | no-resolv 全局接管至 127.0.0.1#7913 | -g gfwlist.txt -d gfw -N | TCP 进 Xray 代理查 8.8.8.8:53 | Watchdog 2 分钟内撤除 no-resolv 恢复直连 |

## 术语定义与 Wikidata 锚定

- **MR-TERM-DNS-TUNNEL (本地 UDP 转 TCP 分域防污染 DNS 隧道)** [Q8767](https://www.wikidata.org/entity/Q8767): 由 dnsmasq 将域名查询委派至本地 UDP 127.0.0.1:7913 的 ChinaDNS-NG，并将可信上游查询经 TCP 127.0.0.1:7914 送入 Xray dokodemo-door 代理出站的双级回环管线。
- **MR-TERM-NAT-REDIRECT (基于 IPSet 门控的透明 NAT TCP 重定向)** [Q11182](https://www.wikidata.org/entity/Q11182): 在 Linux Netfilter PREROUTING 链中，排除局域网与节点白名单后按 mr_gfwlist 或大陆网段集合将目标 TCP 连接透明重定向至本地 3333 端口的转发机制。

## 已核验参考文献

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
