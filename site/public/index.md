# MerlinV2Ray v1.0.2: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包

路由器插件管理面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离（不伤其他共存插件）、Xray 7914 隧道加 ChinaDNS-NG TCP 双进程端口与配置摘要对账，以及每 2 分钟巡检防断网保护，单包 6.11 至 7.24 MiB（建议可用 JFFS 不少于 15 MiB），收录 7 大平台共 67 条机型目录（63 款华硕与 4 款网件改版固件）。

## 一句话脱敏指令交给桌面 AI 自动部署
```text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
```

## 路由器 SSH 单行自动识机型安装
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 七大平台离线包直链（由 version.json 单一清单生成）
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 7.24 MiB / 7,586,554 B): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.13 MiB / 7,478,385 B): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 7.24 MiB / 7,586,544 B): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.24 MiB / 7,586,554 B): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.13 MiB / 7,478,384 B): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.13 MiB / 7,478,382 B): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Xray v25.1.30, 6.11 MiB / 6,409,264 B): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 现场 SSH 排障手册与 Zenodo 学术档案
- FG-2026-01: 路由器分域防污染 DNS（7913/7914 隧道）现场排查与防断网运维指南 (https://merlinv2ray.com/research/split-horizon-dns-tcp-tunnel/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311961
- FG-2026-02: 67 款华硕与网件改版固件路由器选包核对与内核 ABI 现场自检指南 (https://merlinv2ray.com/research/kernel-abi-hardware-compatibility-matrix/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311963
- FG-2026-03: 路由器 JFFS 闪存空间核算、多插件安全共存与一键无损回退指南 (https://merlinv2ray.com/research/transactional-jffs-upgrade-isolation/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311966
- FG-2026-04: VLESS Reality 订阅原子同步、预检排错与路由器透明分流模式配置指南 (https://merlinv2ray.com/research/reality-tls-transparent-gateway-verification/) · Zenodo DOI https://doi.org/10.5281/zenodo.25311968

## 节点与服务端配套
- 现成直营订阅（搬瓦工 Just My Socks，支持 VLESS Reality 自动换 IP）: https://justmysocks.store
- 自有 VPS 一句话自建服务端（同账号开源姊妹项目）: https://v2ray.now/
