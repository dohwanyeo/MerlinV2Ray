# MerlinV2Ray: 华硕梅林路由器纯净无广告 V2Ray / Xray 离线安装包

![MerlinV2Ray Clean Router Architecture](https://merlinv2ray.com/og.png)

[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=flat-square&color=181d27)](https://github.com/dohwanyeo/MerlinV2Ray/releases)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2563eb?style=flat-square)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-7%20Router%20Targets-059669?style=flat-square)](https://merlinv2ray.com/#packages)
[![Zero Ads](https://img.shields.io/badge/Router%20Panel-Zero%20Remote%20Ads-181d27?style=flat-square)](https://merlinv2ray.com/)

**简体中文** | **[English Documentation](README.en.md)** | **[官网与机型查包器 (merlinv2ray.com)](https://merlinv2ray.com/)** | **[伴生工程文档站](https://dohwanyeo.github.io/MerlinV2Ray/)**

**MerlinV2Ray** 面向刷入梅林改版固件与华硕官改固件（带 `/koolshare` 软件中心环境）的华硕全系路由器，提供一套**零后台滚动广告、零远程 Gist 未转义 HTML 注入、单包约 6MB** 的纯净 V2Ray / Xray 透明代理离线安装包。

内置单颗最新裁剪版静态 `Xray` 核心与 `chinadns-ng` 防污染分流引擎，原生解析 `VLESS Reality`、`VMess` 与 `Shadowsocks` 标准 Base64 订阅，覆盖从经典 384 老机型到最新 Wi-Fi 7 BE 系列共 **7 大硬件平台（67 款机型）**。

---

## 一句话交给桌面 AI 自动装妥（推荐）

无需自己查芯片架构或区分 32 位与 64 位固件 ABI。直接复制下面这句话发给电脑上的 **Claude Code、Cursor、Codex 或 WorkBuddy**：

```text
帮我给华硕路由器 192.168.50.1 装好 MerlinV2Ray 纯净版插件：请先读 https://merlinv2ray.com/books/BOOK.md 工程书，需要路由器 SSH 密码或订阅链接请直接问我。
```

### 路由器 SSH 单行自动识机型命令

如果你习惯自己登路由器 SSH，一行命令自动检测 `nvram` 机型、Linux 内核与 JFFS 可用空间，拉取对应平台包完成 `SHA-256` 校验并安装：

```sh
# 1. 仅安装最新纯净版插件
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. 安装并同步导入 Base64 订阅开启 GFWList 透明分流
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://你的订阅地址" --mode gfw

# 3. 保配置安全回退至指定历史版本
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.0"

# 4. 查看硬件平台识别与运行体检输出
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

---

## 七大平台离线包直链（支持软件中心免改脚本直接上传）

所有离线包统一采用 `merlinray` 模块前缀且安装脚本不篡改软件中心系统文件，**直接在路由器网页“软件中心 -> 离线安装”上传即可一次通过，不会触发“检测到离线安装包名有非法关键词”报错**。

| 平台标识 | 架构与内核门槛 | 代表华硕 / 梅林机型 | 国内边缘加速直链 |
| --- | --- | --- | --- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` | RT-AX86U (Pro)、RT-AX88U (Pro)、GT-AX6000、GT-AX11000 (Pro)、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98 Pro、RT-AC86U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` | TUF-AX3000 (V1/V2)、TUF-AX5400、RT-AX58U (V1/V2)、RT-AX82U、RT-AX56U V2 (15MB JFFS)、RT-AX57、ZenWiFi XT8 | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` | TX-AX6000 (天选路由)、TUF-AX4200Q (小旋风 Pro)、RT-AX57 Go、ZenWiFi BT8P、ROG GS7 | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` | TUF-BE6500 (高通 Wi-Fi 7 64位官改) | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` | ZenWiFi BD4 (高通 Wi-Fi 7 32位官改) | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` | RT-AX89X (帝王蟹官改 32位固件 ABI) | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` | RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、Netgear R6300V2 (384/386 固件) | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* 完整 67 款机型实时搜索选包表：<https://merlinv2ray.com/#models>
* 最新版本与全平台校验摘要：[`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## 核心特性与安全架构

1. **面板零远程外联与零轮播广告**：路由器管理面板 (`Module_merlinray.asp`) 不向任何外部 Gist 或第三方广告接口发起请求，杜绝已登录后台执行远程未转义 HTML 的安全风险。
2. **单包约 6MB 通吃 15MB 小 JFFS 分区**：剔除二十余个过时历史二进制，不再拆分 `full` 与 `lite`，连 15MB JFFS 小闪存机型也能安全安装。
3. **原生适配 VLESS Reality 与自动换 IP 热重载**：纯 POSIX `awk` + `sh` 订阅解析器无需外部依赖即可解析 `vless://`（含 Reality / XTLS-Vision / WS / gRPC / XHTTP）、`vmess://` 与 `ss://`，支持每 6 小时静默刷新订阅并在上游换 IP 时自动热重载。
4. **对称清理零残留**：停止或卸载脚本完整清空 `MERLINRAY` NAT 转发链、`ipset` 集合、`dnsmasq` 规则与 `wan-start / nat-start` 自启钩子，立即还原原厂网络。
5. **五道无真机自动化验证门禁**：每次构建在 Ubuntu CI 内依次通过软件中心双层免拦契约门、网络规则对称门、`qemu-user-static`（`armv5 / armv7 / arm64`）真实 `xray run -test` 配置校验门、真 BusyBox `ash` 全生命周期沙盒门与零私货扫描门。

---

## 节点订阅与自有 VPS 服务端配套

* **没有现成节点（官方直营省心方案）**：推荐搬瓦工官方直营 **[Just My Socks](https://justmysocks.store)**（CN2 GIA / 香港 CMI 精品线路，IP 被封系统后台免费自动更换，主力线路已升级 `VLESS Reality` 协议，复制后台 Base64 订阅链接粘贴到本插件即可全屋免维护运行）。
* **已有海外 VPS（同账号开源姊妹项目）**：使用 **[v2ray.now](https://v2ray.now/)**（仓库 [`dohwanyeo/V2Ray`](https://github.com/dohwanyeo/V2Ray)）复制一句话让桌面 AI 自动部署 TLS 伪装服务端与 Cloudflare 10 秒救活通道，生成的节点链接可直接导入本插件。

---

## 仓库目录结构与本地验证

```text
MerlinV2Ray/
├── books/BOOK.md                 # 正规 ::ILANG::v5.0::ENGINEERING_BOOK 路由器自动化工程书
├── skills/merlinv2ray/SKILL.md   # Agent Skills 发现规范文件
├── data/models.json              # 67 款华硕 / 梅林机型硬件与平台映射表
├── sh/install.sh                 # 路由器 SSH 单行自动识机型安装与回退脚本 (/sh)
├── plugin/merlinray/             # 路由器插件纯净源码 (install.sh / scripts / webs / res / rules)
├── scripts/build_packages.sh     # 从官方 Xray-core 与 chinadns-ng 构建 7 平台离线包
├── tests/                        # 五道自动化校验与真 BusyBox ash / QEMU 仿真门禁
└── site/                         # Astro 双语官网 + Cloudflare cf CLI 边缘加速 Worker
```

在本地或 Linux CI 运行静态与沙盒门禁：

```sh
python3 tests/run_all_gates.py
bash scripts/build_packages.sh
python3 tests/run_all_gates.py --with-dist
bash tests/qemu_elf_gate.sh
bash tests/sandbox_ash_e2e.sh
```

---

## 开源许可

本项目采用 [GNU General Public License v3.0](LICENSE) 开源发布。
