# RG-2026-08: 搬瓦工官方 Just My Socks 导入华硕梅林与官改路由器完整设置教程

- **分类**: 订阅接入专篇 · 搬瓦工 Just My Socks 路由器联动
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/just-my-socks-merlin-router/

很多家庭主路由用户不想自己维护海外 VPS、盯证书续签或者半夜处理节点 IP 被封，同时又不敢买随时可能跑路的个人小机场。搬瓦工（IT7 Networks）官方直营的 Just My Socks 提供电信 CN2 GIA 与香港移动 CMI 专线且后台免费自动换新 IP，配合 MerlinV2Ray 的域名订阅与定时原子同步，非常适合主路由常年无人值守运行。

## 本教程适用离线安装包直连下载

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 套餐类型参考 (详见 justmysocks.store) | 核心回程线路 | 推荐路由器分流模式 | 适合家庭宽带与场景 |
| --- | --- | --- | --- |
| LA 500 / LA 1000 (洛杉矶主力款) | 电信双程 CN2 GIA + 联通 AS9929 / 移动直连 | GFWList 按需分流 (--mode gfw) | 全网性价比首选：网页查阅、4K 视频与开发工具日常常开 |
| Tokyo / HK CMI+CTG (东京 / 香港直连) | 香港移动 CMI + 电信 CTG 低延迟直连 | GFWList 或大陆白名单 (--mode chn) | 对延迟敏感的远程桌面、语音会议与外贸办公 |
| HK IPLC / HK CN2 GIA (香港旗舰专线) | 三网顶级直连，极低晚高峰抖动 | GFWList 按需分流（节省高价值专线流量） | 高要求商务办公与多设备低延迟场景（注意核对月流量额度） |

## 1. 复制域名版订阅链接（不要只复制写死 IP 的单条节点）

登录 Just My Socks 后台（套餐中文对照与选型可参考 justmysocks.store）打开你的有效服务详情页，切到“Subscription”选项卡，复制完整的 https:// 订阅地址。建议优先使用带域名形式下发的订阅参数（不要手抄写死某个纯数字 IP 的旧链接），因为 Just My Socks 的核心卖点就是当某个出口 IP 偶发受阻时，机房探测系统会在几分钟内免费自动切换到全新可用 IP。

把这条订阅链接粘贴进路由器“软件中心 -> MerlinV2Ray”的 mr_sources 输入框，点击“同步节点”，列表中就会自动解析出包含 VLESS Reality 与 VMess 在内的多条线路（通常为 c1 至 c5 多个不同机房出口）。

## 2. 开启路由器定时同步与防止电视偷跑月流量技巧

在 MerlinV2Ray 面板开启“定时更新订阅”后，后台任务 mr_sub_sync 会定期拉取最新节点并通过 xray run -test 预检无损更新。即使上游切换了新端口或新节点参数，家里手机和电脑也完全无需手动改配置。

特别提醒家庭主路由玩家：像 LA 500（每月 500GB）或香港低延迟套餐均按月计流量。在路由器上请务必选择“GFWList 按需分流”模式，切勿长开“全局模式”，否则家里客厅电视刷国内 4K 爱奇艺/B站或电脑下载国内 Steam 国服游戏更新包会把宝贵的专线流量白白消耗掉。

## 3. 节点优选建议：主力选 VLESS Reality 或 CN2 GIA 专线节点

Just My Socks 一组订阅通常同时包含多条不同路由策略的服务器（例如洛杉矶套餐内含 CN2 GIA 节点与专门优化大带宽下载的节点）。在 MerlinV2Ray 节点列表选中延迟最低的 VLESS Reality 或主力 GIA 节点保存应用后，可点击面板“连通性探测”一眼确认国内直连与海外出口双绿。

```sh
# 也可在路由器 SSH 一行导入 Just My Socks 订阅并设为最省流量的 gfw 模式：
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub 'https://你的JMS订阅链接' --mode gfw
```

## 常见问题解答

1. **Just My Socks 在路由器上跑有设备数量限制吗？** 把订阅装在华硕梅林或官改主路由器上有一个天然好处：全家所有手机、平板、电脑与 Apple TV 汇总后只作为路由器这 1 个出口终端与上游建立复用连接，不会像每台设备单独开客户端那样轻易触发并发设备数限制。
2. **宽带如果拉取不到 Just My Socks 的订阅链接怎么解决？** Just My Socks 后台提供备用订阅镜像域名。换成备用订阅域名，或者先在手机上打开订阅链接把解码出来的多条 vless:// / vmess:// 节点直接粘贴进 MerlinV2Ray 的 mr_sources 单框即可立即连通。
3. **新买不确定本地宽带晚高峰跑得快不快怎么办？** 搬瓦工官方支持支付宝付款，且新订单在 7 天内且使用流量未超过总额度 10% 的前提下可在后台申请原路全额退款，非常适合买回先在自家路由器上实测晚高峰 4K 表现。
