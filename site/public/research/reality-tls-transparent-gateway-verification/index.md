# FG-2026-04: VLESS Reality 订阅原子同步、预检排错与路由器透明分流模式配置指南

- **适用版本**: MerlinV2Ray v1.0.2
- **底层学术档案**: [TR-2026-04 (10.5281/zenodo.25311968)](https://dohwanyeo.github.io/MerlinV2Ray/research/reality-tls-transparent-gateway-verification/)
- **下载英文原文 PDF**: https://merlinv2ray.com/research/reality-tls-transparent-gateway-verification/paper.pdf (14247 B, MD5 061c2fd73b2abc77a4b8f3de19c238cb)

粘贴订阅链接或单条节点后点击同步却没生效？MerlinV2Ray 内置纯 POSIX awk 解析器与同分区候选配置预检机制：只有通过 xray run -test 校验的合法配置才会替换正式节点表，上游偶发抽风返回残缺数据时路由器会自动保留旧节点不断网。

## 现场 SSH 终端核验与处置速查表

| 分流模式 | SSH 模式参数 | 流量转发规则 | 推荐适用家庭场景 |
| --- | --- | --- | --- |
| GFWList 按需分流 | --mode gfw | 仅匹配 gfwlist 列表的域名走 7914 隧道并写 ipset 代理，其余全部直连 | 绝大多数家庭宽带首选：国内视频网银满速直连，海外按需走代理 |
| 大陆白名单模式 | --mode chn | 目的 IP 不在 chnroute 大陆网段表内的非局域网 TCP 流量全部走透明代理 | 适合重度海外开发者、外贸办公或大量长尾海外独立站访问场景 |
| 全局透明代理 | --mode global | 除局域网保留段与节点服务器自身 IP 外，全屋 TCP 与 DNS 均走代理隧道 | 仅用于临时排障或海外流媒体解锁测试，日常不建议长期开启 |

## 第一步：接入 Just My Socks 或自建 VLESS Reality 节点的标准姿势

无论使用搬瓦工直营 Just My Socks 后台提供的 Base64 订阅链接，还是通过姊妹项目 v2ray.now 自建生成的 vless:// Reality 节点，均可直接粘贴到路由器“软件中心 -> MerlinV2Ray”面板，或在 SSH 执行 mr_sub.sh sync。

解析器会自动识别 security=reality、pbk（PublicKey）、sid（ShortId）、sni 与 fp（uTLS 浏览器指纹，缺省自动补齐 chrome 指纹），无需手工编写复杂的 JSON 配置文件。

## 第二步：订阅更新失败时如何用预检命令一眼定位坏参数

若手动拼写的节点链接格式有误（例如 Reality 公钥长度不对或端口超界），mr_sub.sh 会在同分区暂存文件 .xray_new.$$.json 上执行 /koolshare/merlinray/bin/xray run -test -c 进行严格预检并自动拦截，原运行中节点不受影响。

在 SSH 执行 /bin/sh /koolshare/scripts/mr_status.sh probe check_net 即可实时查看双进程存活状态、国内直连 HTTP 204 延迟与海外代理出口连通状态。
