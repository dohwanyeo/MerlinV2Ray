# MerlinV2Ray v1.0.2: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包

路由器插件管理面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离（不伤其他共存插件）、Xray 7914 隧道加 ChinaDNS-NG TCP 双进程端口与配置摘要对账，以及每 2 分钟巡检防断网保护，单包 6.11 至 7.23 MiB（建议可用 JFFS 不少于 15 MiB），收录 7 大平台共 67 条机型目录（63 款华硕与 4 款网件改版固件）。

## 一句话脱敏指令交给桌面 AI 自动部署
```text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
```

## 路由器 SSH 单行自动识机型安装
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 七大平台离线包直链（国内边缘加速）
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30, 6.11 MiB): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 系统工程技术报告 (Zenodo DOIs)
- TR-2026-01: 嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构 (https://doi.org/10.5281/zenodo.25311961)
- TR-2026-02: 面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵 (https://doi.org/10.5281/zenodo.25311963)
- TR-2026-03: 路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制 (https://doi.org/10.5281/zenodo.25311966)
- TR-2026-04: 面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证 (https://doi.org/10.5281/zenodo.25311968)

## 节点与服务端配套
- 现成直营订阅（搬瓦工 Just My Socks，支持 VLESS Reality 自动换 IP）: https://justmysocks.store
- 自有 VPS 一句话自建服务端（同账号开源姊妹项目）: https://v2ray.now/
