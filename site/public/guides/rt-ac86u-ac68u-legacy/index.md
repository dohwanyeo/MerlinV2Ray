# RG-2026-05: 经典神机 RT-AC86U 与 RT-AC68U / AC88U / R7000 梅林 384/386 科学上网指南

- **分类**: 热门机型专篇 · AC86U 与 AC68U/R7000 经典老机
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/rt-ac86u-ac68u-legacy/

RT-AC68U、RT-AC86U、RT-AC88U 与网件 R7000 至今仍在成千上万家庭与工作室服役。但很多玩家在 2025 至 2026 年更新第三方核心后发现 AC68U / R7000 直接报错“FATAL: kernel too old”彻底罢工，也有人把 64 位的 RT-AC86U 误当成 32 位老机装错包。看清下面两代架构边界，十年前的老路由照样稳跑 VLESS Reality。

## 本教程适用离线安装包直连下载

- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 老款路由器型号 | 梅林 / 官改固件代际 | 处理器与 Linux 内核 | 必选离线安装包 (v1.0.15) |
| --- | --- | --- | --- |
| RT-AC86U / GT-AC2900 | 梅林改版 384 / 386 / 官改 | BCM4906 · aarch64 (64位 HND) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB · Xray v26.11.9) |
| GT-AC5300 (八爪鱼一代) | 华硕官改 384 / 386 | BCM4908 · aarch64 (64位 HND) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB · Xray v26.11.9) |
| RT-AC68U / RT-AC66U B1 | 梅林改版 380(需升384/386) | BCM4708 · armv7l (32位) · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |
| RT-AC88U / RT-AC3100 / RT-AC5300 | 梅林改版 384 / 386 | BCM4709 · armv7l (32位) · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |
| 网件 R7000 / R6300V2 | 酷友社移植梅林改版 384 / 386 | BCM4709 / 4708 · armv7l · Linux 2.6.36.4 | merlinray_arm.tar.gz (6.16 MiB · Go 1.23 Xray v25.1.30) |

## 1. 攻克 Linux 2.6.36“FATAL: kernel too old”崩溃根因

Go 语言官方从 Go 1.24 起彻底移除了对 Linux 3.2 以下内核的系统调用支持，而 RT-AC68U、RT-AC88U、RT-AC5300 与网件 R7000 的博通 SDK 永远定格在 Linux 2.6.36.4。这就是为什么网上直接搬运新版通用 Xray 二进制的插件装上去全部静默崩溃。

MerlinV2Ray 采用双工具链独立构建：针对 arm 老机型专版（merlinray_arm.tar.gz，仅 6.16 MiB / 6,460,752 B）严格锁定 Go 1.23.6 工具链编译 Xray v25.1.30（完整支持 VLESS Reality、uTLS 指纹与 VMess AEAD）与静态 musl 版 ChinaDNS-NG，且每次发版均通过 QEMU armv7 用户态真跑测验。

## 2. 别选错：RT-AC86U 其实是 64 位现代架构（hnd_v8）

虽然名字只差一个数字，RT-AC86U（以及同平台的 GT-AC2900、GT-AC5300）是华硕第一代切入博通 HND 64 位平台（BCM4906 / BCM4908，Linux 4.1，aarch64）的分水岭机型。给 RT-AC86U 安装时请直接下载 64 位的 merlinray_hnd_v8.tar.gz，享受最新 Xray v26.11.9 核心与 ARMv8 硬件加密加速。

## 3. 老机 48MB / 64MB JFFS 分区清理与轻量运行调优

RT-AC68U 与 R7000 的 /jffs 分区较小，长年运行往往塞满了未清理的旧插件残余和历史系统日志。安装前建议进 SSH 运行下方三条命令查看剩余空间并清掉无用旧缓存，留出 15 MiB 以上余量：

由于老机双核 BCM4708 内存仅 256MB，MerlinV2Ray 默认使用纯静态内存表与零外部请求的极简控制面板，常驻内存占用极低，建议日常选择“GFWList 按需分流”以减轻老 CPU 负担。

```sh
df -Pk /jffs
rm -f /tmp/*.tar.gz /jffs/syslog.log-1 2>/dev/null
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 常见问题解答

1. **还在用远古 380 梅林固件的 RT-AC68U 或 R7000 能直接装吗？** 380 世代的软件中心架构（dbus 旧接口）早已停服。请先升级到酷友社 384 或 386 梅林改版固件（1.5 代软件中心），即可完美安装运行 merlinray_arm.tar.gz。
2. **RT-AC68U 专版里的 Xray v25.1.30 支持 VLESS Reality 吗？** 完全支持。Xray v25.1.30 是官方针对 Go 1.23 / Linux 2.6.36 环境完整保留 VLESS-XTLS-Reality、uTLS 浏览器指纹伪装、VMess AEAD 与 Shadowsocks 2022 的稳定版本。
3. **网件 R6400 / R6900 刷了 R7000 同款 386 梅林固件能装吗？** 只要底层为 BCM4708 / BCM4709（uname -m 输出 armv7l、内核 2.6.36.4）且带有正常工作的 /koolshare 软件中心，同样适用 merlinray_arm.tar.gz。
