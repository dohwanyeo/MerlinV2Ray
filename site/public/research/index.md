# 梅林路由器透明代理现场运维、端口核验与 SSH 排障实操手册 (v1.0.10)

本工程栏目面向日常管理华硕梅林与改版固件路由器的实操玩家，将四项底层架构机制转化为可直接复制进路由器 SSH 终端执行的现场核验清单、故障定位步骤与安全回退指令。如需查阅理论推导、同行评审参考文献与永久归档原文，请点击各篇底部的 Zenodo DOI 学术档案入口。

## 现场排障实操手册目录
- **FG-2026-01**: [路由器分域防污染 DNS（7913/7914 隧道）现场排查与防断网运维指南](https://merlinv2ray.com/research/split-horizon-dns-tcp-tunnel/) · 学术全文: https://dohwanyeo.github.io/MerlinV2Ray/research/split-horizon-dns-tcp-tunnel/ (DOI 10.5281/zenodo.25311961) · [英文原文 PDF](https://merlinv2ray.com/research/split-horizon-dns-tcp-tunnel/paper.pdf)
- **FG-2026-02**: [67 款华硕与网件改版固件路由器选包核对与内核 ABI 现场自检指南](https://merlinv2ray.com/research/kernel-abi-hardware-compatibility-matrix/) · 学术全文: https://dohwanyeo.github.io/MerlinV2Ray/research/kernel-abi-hardware-compatibility-matrix/ (DOI 10.5281/zenodo.25311963) · [英文原文 PDF](https://merlinv2ray.com/research/kernel-abi-hardware-compatibility-matrix/paper.pdf)
- **FG-2026-03**: [路由器 JFFS 闪存空间核算、多插件安全共存与一键无损回退指南](https://merlinv2ray.com/research/transactional-jffs-upgrade-isolation/) · 学术全文: https://dohwanyeo.github.io/MerlinV2Ray/research/transactional-jffs-upgrade-isolation/ (DOI 10.5281/zenodo.25311966) · [英文原文 PDF](https://merlinv2ray.com/research/transactional-jffs-upgrade-isolation/paper.pdf)
- **FG-2026-04**: [VLESS Reality 订阅原子同步、预检排错与路由器透明分流模式配置指南](https://merlinv2ray.com/research/reality-tls-transparent-gateway-verification/) · 学术全文: https://dohwanyeo.github.io/MerlinV2Ray/research/reality-tls-transparent-gateway-verification/ (DOI 10.5281/zenodo.25311968) · [英文原文 PDF](https://merlinv2ray.com/research/reality-tls-transparent-gateway-verification/paper.pdf)

## 常用路由器 SSH 救急命令
- 一键自动识机型安装: `curl -4fsSL https://merlinv2ray.com/sh | sh`
- 全链路 7914 端口与配置摘要体检: `curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor`
- 秒切回宽带运营商原厂 DNS: `/bin/sh /koolshare/scripts/mr_config.sh stop`
- 保留节点回退历史版本: `curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1`
