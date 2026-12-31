# RG-2026-04: 华硕 RT-AX86U / Pro、RT-AX88U / Pro 与 GT-AX6000 梅林科学上网完整教程

- **分类**: 热门机型专篇 · 博通 Wi-Fi 6 主力旗舰
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/rt-ax86u-ax88u-pro-gt-ax6000/

RT-AX86U、RT-AX86U Pro、RT-AX88U / Pro 与红蜘蛛 GT-AX6000 是目前国内梅林改版与官改固件保有量最大的主力机型（统属博通 HND 64 位平台）。本篇同时列出容易混淆的 RT-AX82U、RT-AX58U、RT-AX56U V2 与帝王蟹 RT-AX89X 差异，帮你避开选错位宽与 15MB 小闪存机型的安装坑。

## 本教程适用离线安装包直连下载

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_qca.tar.gz` (7.18 MiB / 7,532,969 B, Xray v26.11.9, SHA-256 `74dbbdb7ea45138e388a76c79f309c35e863d142c10e0ddbf632fe827cb4bba0`): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| Wi-Fi 6 路由器型号 | 固件环境 | 处理器与内核位宽 | 对应离线包 (v1.0.15) |
| --- | --- | --- | --- |
| RT-AX86U / RT-AX88U / GT-AX11000 | 梅林改版 / 官改 386/388 | BCM4908 · aarch64 (64位) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX86U PRO / RT-AX88U PRO / GT-AX6000 | 梅林改版 / 官改 388/3006 | BCM4912 · aarch64 (64位) · Linux 4.19 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX86S / RT-AX68U / RT-AX92U | 梅林改版 / 官改 | BCM4906 · aarch64 (64位) · Linux 4.1 | merlinray_hnd_v8.tar.gz (7.29 MiB) |
| RT-AX82U / V2、RT-AX58U / V2、ZenWiFi XT8 | 梅林改版 / 官改 | BCM6750 / 6755 / 6756 · armv7l (32位) | merlinray_hnd.tar.gz (7.18 MiB) |
| RT-AX56U V2 / RT-AX57 (小闪存机型) | 华硕官改 (15MB JFFS) | BCM6755 / 6756 · armv7l (32位) | merlinray_hnd.tar.gz (7.18 MiB) |
| RT-AX89X (双万兆帝王蟹) | 华硕官改 | 高通 IPQ8074 · armv7l (32位ABI) · Linux 4.4 | merlinray_qca.tar.gz (7.18 MiB) |

## 1. BCM4908 与 BCM4912 旗舰（AX86U / AX88U / GT-AX6000）标准安装流程

上述全系博通 64 位旗舰（含双核简配版 RT-AX86S 与网件梅林改版 RAX80）统一使用 merlinray_hnd_v8.tar.gz（7.29 MiB，SHA-256 前缀 8169ef630baef21a）。进入路由器后台“软件中心 -> 离线安装”，上传该包等待日志打印 XU6J03M6 即完成安装。

如果你以前在路由器上装过其他旧式代理工具，强烈建议先将旧工具停用（无需格式化 JFFS），因为同一时刻只能由一个插件接管 iptables PREROUTING 3333 端口与 dnsmasq 分域解析；MerlinV2Ray 的所有二进制均隔离在 /koolshare/merlinray/bin 私有目录，绝不会破坏你软件中心里的 DDNS、穿透或其他工具。

## 2. 三个高频易错机型提醒：AX82U / AX58U、AX56U V2 与帝王蟹 AX89X

第一，RT-AX82U、RT-AX58U 和 ZenWiFi XT8 虽然名字带 AX82 / XT8，但芯片是 BCM6750/6755/6756，系统用户态为 32 位 armv7l，必须选 merlinray_hnd.tar.gz。

第二，RT-AX56U V2 与 RT-AX57 官改固件受限于闪存布局，可用 JFFS 分区总共只有约 15 MiB。好在 merlinray_hnd.tar.gz 压缩体积控制在 7.18 MiB，首次全新安装可直接装入；后续升级该类 15MB 极限小闪存机型时，若空间不足以同时放下双份备份快照，先卸载旧版再传新版（节点配置可提前导出保存）即可稳过。

第三，八爪帝王蟹 RT-AX89X 采用高通 IPQ8074 企业级平台，内核虽为 64 位但官改用户态为 32 位 armv7l（Linux 4.4），请专门下载 merlinray_qca.tar.gz（7.18 MiB）。

## 3. 家庭主路由不断网验证与一键体检

在面板填好订阅并开启开关后，你可以随时在 SSH 终端跑下面两条只读命令，确认本地 7913/7914 防污染 DNS 隧道、配置哈希一致性以及国内外双路 HTTP 204 连通延迟：

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
/bin/sh /koolshare/scripts/mr_status.sh probe check_net
```

## 常见问题解答

1. **原版英文 Asuswrt-Merlin 固件（没刷酷友社改版）能装离线包吗？** 原版英文梅林固件不含 /koolshare 软件中心网页框架。请刷入 KoolCenter / 酷友社维护的同版本号梅林改版固件（带软件中心），即可直接在网页上传离线包并使用可视化管理面板。
2. **RT-AX86U 和新款 RT-AX86U Pro 离线包通用吗？** 完全通用。两者虽然内核分别是 Linux 4.1（BCM4908）与 Linux 4.19（BCM4912），但同属 64 位 aarch64 hnd_v8 平台，共用 merlinray_hnd_v8.tar.gz。
3. **GT-AX6000 开启双线路（Dual WAN）或每天定时重拨会影响插件吗？** 不会。每次 WAN 重拨后系统触发 nat-start 回调，MerlinV2Ray 会在事务锁保护下自动检查并恢复 iptables 透明转发规则，不会冲掉正在工作的代理连接。
