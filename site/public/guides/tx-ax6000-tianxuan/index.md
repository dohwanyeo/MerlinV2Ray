# RG-2026-02: 华硕天选路由器 TX-AX6000 官改科学上网设置与 mtk 离线包安装教程

- **分类**: 热门机型专篇 · 联发科天选与魔盒
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/tx-ax6000-tianxuan/

华硕天选路由器（TX-AX6000）凭借双 2.5G 网口与 12nm 联发科 Filogic 830（MT7986A 四核 2.0GHz）处理器低温高能效的表现，成为近年来性价比极高的官改主路由。由于它不是博通芯片，没有传统梅林固件，必须刷入华硕官改固件并搭配联发科 64 位专版 merlinray_mtk.tar.gz 使用。

## 本教程适用离线安装包直连下载

- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 联发科平台机型 | 适用固件环境 | 处理器与内核 | 离线安装包与 SHA-256 前缀 |
| --- | --- | --- | --- |
| TX-AX6000 (天选路由) | KoolCenter 华硕官改 | MT7986A (4核 2.0GHz) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| TUF-AX4200Q (小旋风 Pro) | KoolCenter 华硕官改 | MT7986A (4核 2.0GHz) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| RT-AX57 Go (便携旅行路由) | KoolCenter 华硕官改 | MT7981B (双核 1.3GHz) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |
| ZenWiFi BT8P / GS7 / GS-BE7200X | KoolCenter 华硕官改 | MT7988 (Filogic 880) · aarch64 · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB · 2971e345d13f1a0b...) |

## 1. 天选路由器刷机路线区分：华硕官改 vs OpenWrt

在网上搜“天选路由器科学上网”，很多教程教你拆机或刷 U-Boot 转成 OpenWrt，一旦操作失误极易变砖且失去华硕原厂 AiMesh 2.0、游戏端口优先和手机 App 远程管理功能。如果你只想在保留华硕原厂全套界面与无线驱动的前提下稳定跑透明代理，直接刷 KoolCenter 发布的 TX-AX6000 华硕官改固件（与升级原厂固件一样在网页后台上传 .trx/.w 固件包）是最省心的方案。

刷好官改并初始化软件中心后，即可直接安装本项目的 merlinray_mtk.tar.gz，无需改动分区表，随时可无损切回原厂固件。

## 2. 三步离线上传或一行 SSH 自动核验部署

方式一（网页离线安装）：下载 merlinray_mtk.tar.gz（7.29 MiB，精确 7,643,105 B，内置 Xray v26.11.9 与 ChinaDNS-NG 2025.08.09），打开天选路由器后台“软件中心 -> 离线安装”，选择该压缩包上传即可，全程无“非法关键词”拦截。

方式二（SSH 一行命令）：在“系统管理 -> 系统设置”开启 SSH（默认端口 22）后，粘贴下方命令，脚本会自动检测 mtk 平台标识、校验 RSA-2048 签名与 SHA-256 摘要，并把二进制隔离安装在 /koolshare/merlinray/bin 私有目录：

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
# 装完随时跑一次 7914 隧道与端口健康体检：
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

## 3. Filogic 830 跑 VLESS Reality 的算力优势与双 2.5G 口注意事项

MT7986A 原生带有 ARMv8 Crypto 硬件指令集（AES / SHA1 / SHA256 / PMULL），在 Linux 5.4 64 位环境下运行 VLESS-XTLS-Reality 或 VMess-AEAD-GCM 时单核加密吞吐可轻松跑满千兆宽带，且日常待机温度比老一代博通机型低 10℃ 以上。

如果你使用了天选路由器的双 2.5G 网口（例如 2.5G WAN 拨号 + 2.5G LAN 接交换机），切换 WAN 口模式或重新 PPPoE 拨号时，固件会自动触发 /jffs/scripts/nat-start 钩子，MerlinV2Ray 会在共享事务锁内自动补齐 MERLINRAY 转发链，无需手动重启插件。

## 常见问题解答

1. **TX-AX6000 有梅林固件吗？还是只能刷官改？** Asuswrt-Merlin 上游仅维护博通（Broadcom）芯片机型，联发科芯片的 TX-AX6000 没有梅林固件，刷 KoolCenter 出品的华硕官改固件即可获得完整的软件中心支持并安装 merlinray_mtk.tar.gz。
2. **出差用的便携路由 RT-AX57 Go 也是装这个 mtk 包吗？** 是的。RT-AX57 Go 搭载联发科 MT7981B（64 位 aarch64，Linux 5.4），在酒店连公共 Wi-Fi 中继（WISP 模式）后开启 MerlinV2Ray，随身笔记本和手机连上就能自动分流且零广告。
3. **ROG 魔盒 GS7 和 ZenWiFi BT8P 选哪个离线包？** 这两款联发科 Filogic 880（MT7988）Wi-Fi 7 官改机型同样运行 Linux 5.4 aarch64 用户态，直接安装 merlinray_mtk.tar.gz 即可。
