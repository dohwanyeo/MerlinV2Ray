# RG-2026-07: 梅林科学上网插件订阅更新失败、DNS 污染与手机连 Wi-Fi 不走代理修复指南

- **分类**: 高频排障专篇 · 订阅失败与防断网修复
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/subscription-fail-dns-fix/

路由器端跑透明代理和电脑单机客户端最大的区别在于：主路由一旦 DNS 配错，全屋手机、电视和智能音箱会跟着一起断网；同时手机系统自带的加密 DNS（DoT 853）又可能悄悄绕开路由器分流。对照下面五种真实症状，30 秒内即可在面板或 SSH 精准排雷。

## 本教程适用离线安装包直连下载

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 故障症状表现 | 背后真实技术原因 | 路由器 SSH 诊断或修复命令 |
| --- | --- | --- |
| 点击同步订阅报拉取失败或 0 节点 | 运营商宽带 DNS 污染了订阅域名，或路由器刚重启系统时间停在 2018 年导致 HTTPS 证书校验失败 | date -u 核对时间；确认 ntp_ready=1 后重试，或把备用单条节点直接贴进 mr_sources |
| 电脑能翻，安卓手机连同一 Wi-Fi 打不开海外网 | 安卓“私人 DNS”走 853 端口或 Chrome 走 UDP 443 QUIC 绕过了旧插件规则 | 升级至 MerlinV2Ray v1.0.15（已内置 53 劫持、853 拦截回退与代理集 UDP 443 拒绝） |
| 面板显示运行中，但所有海外域名解析超时 | 上游节点已失效，或从早期版本跨版升级后内存仍跑着无 7914 端口的旧配置 | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor |
| 自建的加密 DNS 服务器（如私人 DoT）被 853 规则拦了 | 防绕过规则默认拦截未授权的 853 流量 | 在面板“IP / 域名白名单”填入该服务器 IP（自动进 mr_whitelist 优先放行） |
| 节点彻底全挂，急需马上恢复家里正常上国内网 | 上游机场或自建 VPS 宕机且尚未触发 2 分钟巡检回退 | /bin/sh /koolshare/scripts/mr_config.sh stop（1 秒撤除 no-resolv 恢复宽带 DNS） |

## 1. 订阅链接拉不下来？先查系统时钟（NTP）再防宽带 DNS 抢答

华硕路由器没有主板纽扣电池，断电重启后系统时间会回到出厂年份，直到 WAN 口拨号成功并完成 NTP 校时后才恢复正确日期。如果此时立刻拉取 https:// 订阅，curl 的 CA 证书有效期检查一定会报错拒绝连接。先在“系统管理 -> 系统设置”把 NTP 服务器改成 ntp.aliyun.com 或 time.apple.com，确认后台系统时间正确后再点同步。

如果时间正常仍拉不下订阅，多半是当地宽带运营商对你的机场订阅域名实施了 DNS 污染。你可以先在已联网的手机或电脑浏览器下载订阅内容（本身就是一段 Base64 文本或节点链接列表），解码后把里面的 vless:// 或 vmess:// 链接直接贴进 MerlinV2Ray 面板的 mr_sources 输入框先跑通代理；一旦代理接管，后续定时更新订阅就会顺畅通过。

## 2. 为什么装了 MerlinV2Ray v1.0.15 后，手机和电视不用逐台改 DNS？

很多家庭设备（例如硬编码了 8.8.8.8 的智能电视盒子、开启了“自动私人 DNS”的安卓手机）不听路由器 DHCP 分配的 DNS 地址。MerlinV2Ray 启动后会在局域网侧自动建立三道防线：第一，将局域网发往任意外部 IP 的 53 端口查询重定向回路由器本机 dnsmasq；第二，对未列入白名单（mr_whitelist）的 853 端口返回标准拒绝包，促使安卓系统自动降级回路由器分域 DNS；第三，对命中代理集的海外目标拒绝 UDP 443，让浏览器平滑切回受控的 TCP 443 加密通道。

## 3. 杜绝“全家断网”的双保险：启动前验活与每 2 分钟自动回退

传统插件在点下启动的瞬间就粗暴写死 dnsmasq no-resolv，一旦节点配置有误，连百度和微信都解析不了。MerlinV2Ray 必须在确认 Xray 7914 入站、ChinaDNS-NG 7913 端口全部进入内核 LISTEN 状态后才切换 dnsmasq；运行中哪怕半夜节点崩溃且单次自愈失败，每 2 分钟执行一次的 mr_watchdog 也会自动清掉接管配置并重启 dnsmasq，确保家人早起刷国内网零感知。

```sh
# 现场查看 3333(0D05)、7914(1EEF)、23456(5BA0) 三个核心端口监听状态：
grep -E ':0D05|:1EEF|:5BA0' /proc/net/tcp
# 紧急一键停用并恢复宽带直连：
/bin/sh /koolshare/scripts/mr_config.sh stop
```

## 常见问题解答

1. **苹果 iPhone / Mac 开启了“iCloud 专用代理”或浏览器内置安全 DNS 有影响吗？** 如果电脑 Chrome 或 Edge 手动强制开启了基于 HTTPS 的安全 DNS（DoH，走 443 端口），建议在浏览器设置中关闭或设为“使用当前服务商”，让路由器统一按分域规则做国内外解析，国内 CDN 选路会更准更快。
2. **遇到罕见机型兼容 bug 怎么一键脱敏上报？** 在电脑或手机打开路由器 SSH 交互终端运行安装与体检命令失败时，脚本会在打印完整 8 项不含任何节点密钥与私网信息的诊断摘要后询问是否上报（默认 N，需手动敲 y 才发送），也可直接到 GitHub Issues 按模板提交。
3. **卸载插件后需要重启路由器才能恢复原厂网络吗？** 不需要重启路由器。点击软件中心卸载或执行 --uninstall 会自动先调 mr_config.sh stop 清空全部自定义 iptables 链、ipset 集合、定时任务与 dnsmasq 规则。
