# MerlinV2Ray v1.0.15: 给华硕与梅林路由器装一个干净、没广告、不断网的 V2Ray 插件

受够了打开路由器后台全是滚动推广横幅、一升级就把别的插件搞崩、或者节点抽风害全家连国内网页都打不开？MerlinV2Ray 管理界面零广告外联、独立目录共存不冲突、节点异常自动切回宽带直连，单包 6.16 至 7.29 MiB（建议可用 JFFS 不少于 15 MiB）进软件中心直接上传就能用，支持 7 大平台共 67 款华硕与网件改版固件机型。

## 桌面 AI 一句话代装
```text
帮我给局域网路由器 192.168.50.1 安装 MerlinV2Ray 纯净版：请先阅读 https://merlinv2ray.com/books/BOOK.md 安装规范并按步骤执行，复用我电脑现有 SSH 配置或打开本地终端让我自行输入密码，全程不要在聊天框索要或回显明文密码。
```

## 老玩家 SSH 一键安装
```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 七大架构离线包总表（国内直连加速，由 version.json 清单生成）
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 7.29 MiB / 7,643,112 B): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.18 MiB / 7,532,968 B): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 7.29 MiB / 7,643,105 B): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.29 MiB / 7,643,105 B): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.18 MiB / 7,532,973 B): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.18 MiB / 7,532,969 B): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Xray v25.1.30, 6.16 MiB / 6,460,752 B): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 为什么很多老玩家换成了这套纯净版
- **路由器后台干干净净零广告**: 彻底移除旧式插件每次打开面板自动拉取外部推广横幅的代码，管理页秒开且外部请求为 0。
- **装卸绝不搞崩同机其他插件**: 核心程序全部放在插件自己的独立目录里，不覆盖软件中心公共文件，开关与卸载只管自己的进程。
- **节点抽风也不会害全家断网**: 启动时确认防污染 DNS 通道真正连通才接管网络，后台每 2 分钟自动巡检，节点异常自动切回宽带默认 DNS。
- **十年前老 AC68U 到新款 Wi-Fi 7 通吃**: 为 RT-AC68U、RT-AC88U 等老机型单独编译兼容专版，新款 AX86U、GT-AX6000 到 BE88U Wi-Fi 7 全系支持 VLESS Reality。
- **升级失败自动还原不丢配置**: 更新版本前自动给旧文件和节点列表做完整备份，意外断电或网络中断也能原样退回。
- **订阅更新先验活再热切换**: 原生支持 VLESS Reality、VMess 与 Shadowsocks 订阅链接，定时更新先在后台测试通过再切换。

## 节点订阅与自建服务端配套
- **Just My Socks (IT7 / 搬瓦工官方直营订阅)**: 电信 CN2 GIA 与香港 CMI 精品线路，IP 被封免费自动换新 IP，支持 VLESS Reality 定时订阅同步 (https://justmysocks.store)
- **自有 VPS 标准节点直连**: 原生兼容自建 VLESS Reality、VMess AEAD 与 Shadowsocks 标准 URI 导入与严格证书校验

## 安装前常见问题
1. **华硕原厂固件或原版英文梅林固件可以直接上传安装吗？** 需要路由器后台带有“软件中心”（常见于酷友社梅林改版固件和华硕官改固件）。未刷过的原厂固件需先刷入对应机型的官改或梅林改版固件。
2. **路由器上已经装了其他工具，再装这个会冲突吗？** 不会冲突。程序完全放在独立专属目录，不覆盖其他插件文件；同一时间建议只开启一个透明代理插件接管网络。
3. **老路由器安装前需要留多少 JFFS 可用空间？** 安装包仅 6.16 至 7.29 MiB，因在线升级会临时备份旧文件防出错，建议可用 JFFS 空间留出 15 MiB 以上。
4. **万一节点失效或者不想用了卸载，会不会导致家里上不了网？** 不会。节点意外挂掉时每 2 分钟巡检会自动恢复宽带默认 DNS，停用或卸载也会干干净净还原网络设置。

## 排障手册与开源归档
- 分机型与协议实战教程总览 (8 篇): https://merlinv2ray.com/guides/
  - [RG-2026-01: 华硕小旋风 / 小旋风 Pro 科学上网教程与三代芯片离线安装包对照](https://merlinv2ray.com/guides/tuf-xiaoxuanfeng-pro-mtk/)
  - [RG-2026-02: 华硕天选路由器 TX-AX6000 官改科学上网设置与 mtk 离线包安装教程](https://merlinv2ray.com/guides/tx-ax6000-tianxuan/)
  - [RG-2026-03: 华硕 RT-BE88U / RT-BE86U / GT-BE98 等 Wi-Fi 7 机型 3006.102 梅林与官改科学上网指南](https://merlinv2ray.com/guides/rt-be88u-be86u-wifi7/)
  - [RG-2026-04: 华硕 RT-AX86U / Pro、RT-AX88U / Pro 与 GT-AX6000 梅林科学上网完整教程](https://merlinv2ray.com/guides/rt-ax86u-ax88u-pro-gt-ax6000/)
  - [RG-2026-05: 经典神机 RT-AC86U 与 RT-AC68U / AC88U / R7000 梅林 384/386 科学上网指南](https://merlinv2ray.com/guides/rt-ac86u-ac68u-legacy/)
  - [RG-2026-06: 华硕梅林与官改软件中心配置 VLESS Reality / Xray 无广告科学上网完整教程](https://merlinv2ray.com/guides/merlin-vless-reality-xray/)
  - [RG-2026-07: 梅林科学上网插件订阅更新失败、DNS 污染与手机连 Wi-Fi 不走代理修复指南](https://merlinv2ray.com/guides/subscription-fail-dns-fix/)
  - [RG-2026-08: 搬瓦工官方 Just My Socks 导入华硕梅林与官改路由器完整设置教程](https://merlinv2ray.com/guides/just-my-socks-merlin-router/)
- 路由器 SSH 排障手册: https://merlinv2ray.com/research/
- AI 自动代装说明: https://merlinv2ray.com/ai/
- 开源协议与永久归档: GPL-3.0 · Zenodo 技术报告归档 https://dohwanyeo.github.io/MerlinV2Ray/ (DOI: https://doi.org/10.5281/zenodo.25817912)
