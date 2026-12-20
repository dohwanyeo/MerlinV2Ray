# FG-2026-01: 路由器分域防污染 DNS（7913/7914 隧道）现场排查与防断网运维指南

- **适用版本**: MerlinV2Ray v1.0.2
- **底层学术档案**: [TR-2026-01 (10.5281/zenodo.25311961)](https://dohwanyeo.github.io/MerlinV2Ray/research/split-horizon-dns-tcp-tunnel/)
- **下载英文原文 PDF**: https://merlinv2ray.com/research/split-horizon-dns-tcp-tunnel/paper.pdf (17044 B, MD5 4ffb0fdc23640fc7214a9daf41ea43df)

当家里手机电脑连上 Wi-Fi 后国内网页变慢、海外域名解析出虚假 IP，或从早期旧版升级后出现“进程在跑却解析超时”时，按下方三步 SSH 现场检查即可在 30 秒内定位并修复 7913/7914 本地隧道链路。

## 现场 SSH 终端核验与处置速查表

| 现场检查项 | 路由器 SSH 执行命令 | 正常期望输出 | 异常现象与一键处置 |
| --- | --- | --- | --- |
| 1. 全链路健康体检 | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor | LOCAL_HEALTHY=1、DNS_TRUST_OK=1、UPSTREAM_OK=1、HEALTH_STATE=healthy、HEALTHY=1 | 若 HAS_7914=0，执行 /bin/sh /koolshare/scripts/mr_sub.sh sync 自动重建新配置 |
| 2. 内核端口十六进制核验 | grep -E ':0D05|:1EEF|:5BA0' /proc/net/tcp | 三行状态列均为 0A (LISTEN)，对应 3333、7914、23456 端口 | 缺 1EEF 说明 Xray 未加载 7914 入站，执行 mr_config.sh restart 触发迁移 |
| 3. 分域解析真回环实测 | nslookup example.com 127.0.0.1 | 立即返回权威 IPv4/IPv6 地址且无 connection timed out | 若超时，检查节点订阅是否过期；可执行 mr_config.sh stop 秒切回宽带直连 |
| 4. 每 2 分钟巡检任务核对 | cru l | grep -E 'mr_watchdog|mr_sub_sync' | 存在 */2 * * * * mr_watchdog 与定时订阅同步两行 | 执行 mr_config.sh start 会自动补齐两条守护 cron 任务 |

## 第一步：识别“伪在线”与 7914 隧道配置漂移

许多用户在升级路由器插件后只看面板上的 PID 数字，忽略了运行中进程实际加载的内存配置可能仍是旧版文件。MerlinV2Ray v1.0.12 在每次启动成功时都会把磁盘 /koolshare/merlinray/xray.json 的 SHA-256 摘要记入 skipd 键值 mr_loaded_cfg_hash。

在 SSH 终端运行 --doctor 时，脚本会同时核对磁盘配置是否含有 127.0.0.1:7914 入站、运行摘要是否与磁盘一致，以及内核 /proc/net/tcp 与 /proc/net/udp 套接字是否真正处于监听态，彻底杜绝绿灯断网。

## 第二步：验证进程意外崩溃时的 2 分钟自动恢复直连

主路由负责全屋智能家居、电视与手机的域名解析，绝不能因为上游节点失效导致国内网站一起瘫痪。当 ChinaDNS-NG 或 Xray 因极端内存不足退出时，每 2 分钟触发一次的 mr_watchdog 会先尝试一次带语法预检的自愈重启。

若单次自愈仍未通过端口验活，巡检脚本会立即删掉 /jffs/configs/dnsmasq.d/merlinray.conf 中的 no-resolv 接管配置并执行 service restart_dnsmasq，让全屋设备自动回到运营商直连 DNS，同时保留后台定时同步任务等待节点恢复。
