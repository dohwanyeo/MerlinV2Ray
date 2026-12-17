# TR-2026-04: 面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311968](https://doi.org/10.5281/zenodo.25311968) (Concept DOI: 10.5281/zenodo.25311967)
- **PDF (14247 bytes, MD5 061c2fd73b2abc77a4b8f3de19c238cb)**: https://merlinv2ray.com/research/reality-tls-transparent-gateway-verification/paper.pdf
- **License**: CC BY 4.0

## 摘要

现代被动深度包检测与主动探测系统通过核查 TLS 1.3 ClientHello 的密码套件排序、扩展字段布局与 ALPN 协商特征，能够快速识别非浏览器特征的传统代理握手（Frolov 与 Wustrow，2019）。尽管 Xray-core 原生提供了结合 uTLS 浏览器指纹伪装的 VLESS-XTLS-Reality 协议，但传统路由器插件常受限于精简版 BusyBox 环境（无 Python、无 jq）而无法可靠解析 pbk、sid、spx、flow 等参数，甚至在路由器后台网页植入远程 Gist 广告拉取与隐蔽遥测。本报告详细拆解了 MerlinV2Ray 基于纯 POSIX awk 的零依赖多协议解析器（原生兼容 VLESS Reality/TLS、VMess 与 Shadowsocks 订阅），并论证了在无物理路由真机条件下通过五道 CI 自动化门禁（静态契约、规则对称性、QEMU 跨架构双进程回环、BusyBox ash 故障注入与零广告零密钥审计）保障交付质量的方法论。

**Keywords**: TLS 1.3, VLESS Reality, uTLS Fingerprinting, QEMU User-Mode, Reproducible CI Gates, Zero Telemetry, POSIX Awk Parser

## 1. 零外部依赖的纯 POSIX Awk 多协议订阅解析器

华硕路由器的嵌入式用户态为节省闪存体积，默认不包含 Python、Node.js 或 jq，仅提供精简版 BusyBox ash、sed 与 awk。MerlinV2Ray 在 mr_sub.sh 内用纯 POSIX awk 实现了完整的百分号 URL 解码器、URL-Safe Base64 补齐解码器与 JSON 转义器，原生解析 vless://（完整映射 security=reality、pbk、sid、spx、fp=chrome、flow=xtls-rprx-vision 以及 tcp、ws、grpc、xhttp/splithttp、httpupgrade 传输层）、vmess:// Base64 JSON 以及 SIP002/传统双格式 ss:// 节点链接。

所有解析生成的候选配置在落盘替换前，必须先通过真实 Xray 核心的 xray run -test -c 语法及密钥长度校验（例如拦截损坏的 Reality Curve25519 公钥）与 mr_verify_xray_schema 结构核验，任何畸形订阅下发均在暂存区直接阻断，绝不污染线上运行配置。

## 2. 无物理真机环境下的五道自动化门禁验证体系

在缺乏 67 款物理路由真机实验室的条件下，仅靠人工肉眼审阅极易遗漏跨架构二进制兼容与跨版本升级边界缺陷。结合可复现构建与容器隔离思想（Boettiger，2015；Lamb 与 Zacchiroli，2022）以及 QEMU 用户态系统调用转译，MerlinV2Ray 在每次代码推送与标签发版前强制串行执行表 1 所示的五道自动化门禁。

其中第五道门禁专门针对路由器后台页面 Module_merlinray.asp 实施零遥测静态扫描：强制校验所有 <script> 代码块内不得出现任何 http:// 或 https:// 外部网络请求，从代码层面彻底根除传统插件通过远程 Gist 动态注入横幅广告与追踪脚本的后门路径。

## 3. 验证范围与非主张说明

已验证范围：VLESS-Reality、VMess-WS-TLS 与 Shadowsocks 三类协议订阅的确定性解析并经真实 ARM/AArch64 Xray 核心校验通过、本地 UDP 至 TCP DNS 隧道实跑连通、v1.0.0/v1.0.1 真实历史归档包平滑升级以及路由器管理面板零外部脚本请求。

非主张声明：客户端 uTLS 浏览器指纹伪装旨在降低被动 TLS 握手特征识别率（Frolov 与 Wustrow，2019），并不主张可免疫基于长连接包长时序统计的流量分析或目标 IP 封锁。

## 表 1. MerlinV2Ray v1.0.2 发版前五道自动化门禁检验对象与硬拦截条件

| 门禁编号 | 执行环境层 | 核验对象 | 硬性阻断条件 |
| --- | --- | --- | --- |
| Gate 1 | Python 静态与归档字节检查 | 7 大 .tar.gz 包、install.sh、.valid | 出现 CRLF、单包超 10 MiB、.valid 失配、缺完成哨兵 |
| Gate 2 | 网络规则对称性与隔离静态审计 | mr_config.sh、install.sh、uninstall.sh | NAT/ipset/cron 钩子不对称、含 killall、触碰共享目录 |
| Gate 3 | QEMU 用户态仿真 + 本地 DNS 靶场 | 包内真实 ARM/AArch64 双二进制 | ELF 头失配、Go 版本越界、7913->7914 真实域名解析失败 |
| Gate 4 | Linux 挂载命名空间 + BusyBox ash | 真实已发版 v1.0.0/v1.0.1 升 v1.0.2 | 跨代配置迁移或 11 项故障注入任一出现丢数或伪健康 |
| Gate 5 | 面板零遥测与全仓卫生审计 | Module_merlinray.asp、SVG、站点源码 | 脚本含外链请求、密钥泄露、SVG 语法错、违禁标点或内部词 |

## 术语定义与 Wikidata 锚定

- **MR-TERM-UTLS-REALITY (基于 uTLS 浏览器指纹伪装的 VLESS-Reality 出站)** [Q206494](https://www.wikidata.org/entity/Q206494): 采用 Chrome uTLS ClientHello 握手特征伪装、Curve25519 公钥短标识认证（pbk/sid）与 xtls-rprx-vision 流控的 TLS 1.3 代理传输层配置。
- **MR-TERM-QEMU-GATE (跨架构 QEMU 用户态二进制与回环联调门禁)** [Q624699](https://www.wikidata.org/entity/Q624699): 在发版前通过 qemu-arm-static 与 qemu-aarch64-static 直接运行离线包内 ARMv7 与 AArch64 真实 ELF 程序，完成三协议配置预检与本地 UDP 转 TCP DNS 端到端查询的自动化门禁。

## 已核验参考文献

1. Frolov, Sergey, Wustrow, Eric (2019). **The use of TLS in Censorship Circumvention**. *Proceedings 2019 Network and Distributed System Security Symposium*. https://doi.org/10.14722/ndss.2019.23511
2. Rescorla, E. (2018). **The Transport Layer Security (TLS) Protocol Version 1.3**. *RFC Editor*. https://doi.org/10.17487/RFC8446
3. Srisuresh, P., Egevang, K. (2001). **Traditional IP Network Address Translator (Traditional NAT)**. *RFC Editor*. https://doi.org/10.17487/RFC3022
4. Leech, M., Ganis, M., Lee, Y., Kuris, R., Koblas, D., Jones, L. (1996). **SOCKS Protocol Version 5**. *RFC Editor*. https://doi.org/10.17487/RFC1928
5. Dickinson, J., Dickinson, S., Bellis, R., Mankin, A., Wessels, D. (2016). **DNS Transport over TCP - Implementation Requirements**. *RFC Editor*. https://doi.org/10.17487/RFC7766
6. Lu, Shuaibing, Pang, Jianmin, Pan, Yaomin, Tan, Jie, Dai, Tao (2015). **A MPI-Friendly Efficient Static Binary Translator Based on QEMU**. *2015 International Conference on Computer Science and Mechanical Automation (CSMA)*. https://doi.org/10.1109/csma.2015.14
7. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
8. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
9. Wilkinson, Mark D., Dumontier, Michel, Aalbersberg, IJsbrand Jan, Appleton, Gabrielle, Axton, Myles, Baak, Arie (2016). **The FAIR Guiding Principles for scientific data management and stewardship**. *Scientific Data*. https://doi.org/10.1038/sdata.2016.18
