# RG-2026-06: 华硕梅林与官改软件中心配置 VLESS Reality / Xray 无广告科学上网完整教程

- **分类**: 协议与配置专篇 · VLESS Reality 零广告面板
- **适用版本**: MerlinV2Ray v1.0.15 (2026-12-31)
- **网页原文**: https://merlinv2ray.com/guides/merlin-vless-reality-xray/

早期路由器插件不仅打开面板塞满推广横幅，还经常对新型 VLESS Reality 参数（pbk、sid、sni、flow、uTLS 指纹）解析出错，甚至默认放过不安全的伪造证书节点。MerlinV2Ray v1.0.15 将订阅地址、单条链接与客户端出站 JSON 统一合并为一个智能输入框，先过真实内核语法预检再热切换。

## 本教程适用离线安装包直连下载

- `merlinray_hnd_v8.tar.gz` (7.29 MiB / 7,643,112 B, Xray v26.11.9, SHA-256 `8169ef630baef21a981b72256c587de1d05b8339c85e455e89885a0be819dad2`): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- `merlinray_hnd.tar.gz` (7.18 MiB / 7,532,968 B, Xray v26.11.9, SHA-256 `528b6049a7648606bb1f29f21d6c0c4a3eacb82630a6f51474e6ef8dd1d0b8f4`): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- `merlinray_mtk.tar.gz` (7.29 MiB / 7,643,105 B, Xray v26.11.9, SHA-256 `2971e345d13f1a0b67e306e73bab561666e466797deb6138cb691d3d9bdcb69e`): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- `merlinray_arm.tar.gz` (6.16 MiB / 6,460,752 B, Xray v25.1.30, SHA-256 `e74018d6a3f8d7e2fd88c165a760106c6f5a326efb10c8e2737de182c111026b`): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz

## 硬件架构、固件环境与安装包精确对照表

| 支持的输入格式 | 单框 mr_sources 识别示例 | 解析器自动校验项 | 不合规处理策略 |
| --- | --- | --- | --- |
| HTTPS Base64 订阅链接 | https://example-sub.com/api/v1/client/subscribe?token=... | CA 证书校验拉取 + Base64 解码逐行验活 | 上游抽风返回空数据自动保留现网节点不断网 |
| VLESS Reality 节点链接 | vless://uuid@ip:443?security=reality&pbk=...&sid=...&sni=...#HK | 校验 pbk 公钥、sid、sni、xtls-rprx-vision 与 uTLS 指纹（缺省补 chrome） | 缺公钥或端口非法在暂存预检阶段拦截 |
| VMess AEAD / WS + TLS | vmess://eyJhZGQiOi... | 自动适配经典 vnext 与 Xray 26.12+ 平铺写法 | 显式携带 allowInsecure=1/true 的风险节点一律拒收 |
| 客户端出站 JSON 对象 | {"protocol":"vless","settings":...} | 支持粘贴单条 outbound 对象或含 outbounds 数组的完整 JSON | 必须通过 xray run -test 真实内核校验才写入节点表 |

## 1. 一框通吃（mr_sources）：订阅链接、单条 URI 与 JSON 自由混贴

在 MerlinV2Ray v1.0.15 面板中，你不再需要区分“订阅地址栏”和“手动节点栏”。只需在“节点来源（订阅 / 链接 / JSON）”同一个多行文本框里粘贴你的 https:// 订阅地址，同时在下一行贴上你自己海外 VPS 的 vless:// Reality 链接或者服务端导出的客户端出站 JSON，点击“同步节点”或“保存并应用”即可统一汇总到同一张节点选择表中。

为了保护家庭主路由免受中间人劫持，解析器与节点清洗逻辑会强制拦截任何带有 allowInsecure=1（跳过 TLS 证书验证）的危险节点，且生成配置时不再写出已废弃的 allowInsecure 字段，向前兼容未来 Xray 26.12+ 内核规范。

## 2. 三种透明分流模式（GFWList / 大陆白名单 / 全局）怎么选？

1) GFWList 按需分流（默认首选）：只有命中 gfwlist 域名表或自定义黑名单的域名，才会经本地 7913 -> 7914 TCP 隧道交由远程可信 DNS 解析并写入 mr_gfwlist ipset 走代理；家里电视看国内直播、手机刷短视频、网银支付 100% 走宽带原速直连，也最省订阅流量。

2) 大陆白名单模式（chn）：除局域网保留网段与 chnroute 中国大陆 IP 段以外的所有海外公网 TCP 连接全部走透明代理。适合经常访问冷门海外技术博客、长尾外贸独立站或海外游戏联机登录的玩家。

3) 全局代理模式（global）：除节点服务器自身 IP 与局域网外全部流量走代理，仅建议在测试特定地区出口 IP 时临时开启。

## 3. 命令行免开网页快速导入与切换模式（适合远程 SSH 运维）

如果你习惯用 SSH 管理路由器，无需打开浏览器也能一行命令完成订阅写入、分流模式切换与连通性自检：

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub 'https://你的订阅链接' --mode gfw
# 或者直接导入单条自建 VLESS Reality 链接：
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --uri 'vless://uuid@server:443?security=reality&sni=www.microsoft.com&fp=chrome&pbk=公钥&sid=短ID&type=tcp&flow=xtls-rprx-vision#MyReality'
```

## 常见问题解答

1. **MerlinV2Ray 支持 Hysteria2、TUIC 或 SSR 老协议吗？** 为保证单包体积精简在 6.16 至 7.29 MiB 且全系进程绝对稳定，MerlinV2Ray 专注内置官方 Xray 核心，原生支持主流且抗封锁能力最强的 VLESS（含 XTLS-Reality / WS-TLS）、VMess AEAD 与 Shadowsocks（含 SS-2022），不捆绑冗余多核心。
2. **为什么我贴进去的节点提示被安全策略过滤？** 请检查该节点链接是否包含 allowInsecure=1 或 skip-cert-verify=true。跳过证书校验意味着任何中间节点都能解密你的流量，请更换为配置了正规域名证书或标准 VLESS Reality 公钥的节点。
3. **定时更新订阅时如果机场订阅服务器恰好挂了，路由器会断网吗？** 不会。定时同步在临时文件上拉取并校验，一旦拉取失败或节点数为 0，脚本直接丢弃临时文件并保持当前正在运行的 Xray 进程原封不动。
