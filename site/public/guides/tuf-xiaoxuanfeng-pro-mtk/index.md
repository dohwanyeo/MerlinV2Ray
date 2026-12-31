# RG-2026-01: 华硕小旋风 / 小旋风 Pro 科学上网教程与三代芯片离线安装包对照

- **分类**: 热门机型专篇 · TUF 小旋风家族
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/tuf-xiaoxuanfeng-pro-mtk/

华硕 TUF“小旋风”系列在国内销量极高，但四代小旋风分别采用了联发科 64 位、博通 32 位与高通 64 位三种互不兼容的处理器架构。装错离线包会直接触发软件中心架构拦截或进程无法启动，先看下表对号入座，3 分钟即可在官改或梅林软件中心一次装通。

## 本教程适用离线安装包直连下载

- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_ipq64.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `215fb688999c807ada76e12e9235feaa09f799d32559d3b6797698182f24f18f`): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 路由器具体型号 | 俗称与固件要求 | 处理器与系统位宽 | 必选离线安装包 (v1.0.15) |
| --- | --- | --- | --- |
| TUF-AX4200Q | 小旋风 Pro · 华硕官改 | MT7986A · aarch64 (64位) · Linux 5.4 | merlinray_mtk.tar.gz (7.29 MiB, 7,643,105 B) |
| TUF-AX3000 / V2 | 小旋风初代与 V2 · 梅林改版 / 官改 | BCM6750 / BCM6756 · armv7l (32位) · Linux 4.1/4.19 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-AX5400 | TUF 游戏路由 · 梅林改版 / 官改 | BCM6750 · armv7l (32位) · Linux 4.1 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-BE3600 | Wi-Fi 7 小旋风 · 华硕官改 3006.102 | BCM6764L · armv7l (32位) · Linux 4.19 | merlinray_hnd.tar.gz (7.18 MiB, 7,532,968 B) |
| TUF-BE6500 | Wi-Fi 7 小旋风 Pro · 华硕官改 3006.102 | IPQ5322 · aarch64 (64位) · Linux 5.4 | merlinray_ipq64.tar.gz (7.29 MiB, 7,643,105 B) |

## 1. 为什么同样叫“小旋风”，离线安装包却完全不同？

很多新手照搬网上的旧帖给小旋风传 hnd_v8 离线包，结果刚点安装就报错退出。原因很简单：初代 TUF-AX3000、升级款 TUF-AX3000 V2 以及新款 Wi-Fi 7 的 TUF-BE3600 虽然是博通芯片，但它们的固件用户态全部编译为 32 位 armv7l，只能运行 32 位 merlinray_hnd.tar.gz。

而带“Pro”后缀的 TUF-AX4200Q（注意机身底部铭牌带 Q，双 2.5G 网口国行版）换装了联发科 Filogic 830（MT7986A）四核 64 位处理器与 Linux 5.4 内核，必须安装 merlinray_mtk.tar.gz；到了 Wi-Fi 7 世代的 TUF-BE6500，处理器又换成了高通 IPQ5322 四核 64 位平台，对应 merlinray_ipq64.tar.gz。

```sh
uname -m && uname -r && nvram get productid
# 不想人工核对型号？直接在路由器 SSH 运行自动识别安装：
curl -4fsSL https://merlinv2ray.com/sh | sh
```

## 2. 官改或梅林改版固件准备与软件中心直传步骤

所有小旋风国行原厂出厂固件均不带“软件中心”。安装前请确认路由器后台左侧菜单最下方已有“软件中心”图标（TUF-AX3000 / V2 可刷酷友社梅林改版或官改固件，TUF-AX4200Q、TUF-BE3600 与 TUF-BE6500 刷对应机型的 KoolCenter 华硕官改固件），并在“系统管理 -> 系统设置”中确认已开启 JFFS 分区与 SSH 登录。

由于 MerlinV2Ray 的离线包名（merlinray_*.tar.gz）与内部脚本已做合规处理，你不需要像装老旧插件那样进 SSH 删改 ks_tar_install.sh 关键词屏蔽逻辑。直接进入“软件中心 -> 离线安装”，选中上方表格对应的 .tar.gz 文件点击上传，看到 XU6J03M6 完成标志后刷新页面即可打开纯净无广告面板。

## 3. 小旋风硬件加速（Runner / HWNAT）与透明分流共存建议

无论是 TUF-AX4200Q 的联发科硬件加速还是 TUF-AX3000 V2 的博通 Flow Cache，MerlinV2Ray 均通过标准 iptables PREROUTING 与 ipset（mr_gfwlist / mr_chnroute）按目的地址精准劫持需代理的 TCP 连接，国内直连流量仍走硬件快转通道，千兆宽带测速不掉速。

首次配置推荐保持默认的“GFWList 按需分流”模式，在面板单框 mr_sources 中粘贴你的 VLESS Reality 订阅链接或单条节点链接，点击“保存并应用”，等待顶部状态条显示 Xray 与 ChinaDNS-NG 双进程在线且海外连通性探测正常即可。

## 常见问题解答

1. **海外版 TUF-AX4200（不带 Q）和国行小旋风 Pro TUF-AX4200Q 用同一个包吗？** 两者均搭载联发科 MT7986A（Filogic 830）64 位处理器。只要刷入了带 /koolshare 软件中心且 sc-endpoint 标识为 mtk 的官改固件，均使用 merlinray_mtk.tar.gz；装前可在 SSH 运行 uname -m 确认输出为 aarch64。
2. **TUF-AX3000 V2 上传离线包提示 JFFS 空间不足怎么办？** TUF-AX3000 V2 对应的 merlinray_hnd.tar.gz 体积为 7.18 MiB，加上升级事务备份建议留出 15 MiB 可用 JFFS 空间。进路由器后台卸载一两个闲置大插件，或在 SSH 清理 /jffs 下残留的历史 syslog 日志即可。
3. **小旋风开启插件后测速国内网速会变慢吗？** 在默认的 GFWList 或大陆白名单模式下，国内流量完全不经过 Xray 用户态进程，直走路由器原厂转发通道，国内视频、游戏与网银测速不受影响。
