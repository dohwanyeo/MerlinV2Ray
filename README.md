<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/hero-zh-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/hero-zh-light.svg">
  <img alt="MerlinV2Ray 华硕梅林与改版固件纯净无广告透明代理架构" src=".github/assets/hero-zh-light.svg" width="100%">
</picture>

<br>

[![Official Website](https://img.shields.io/badge/WEBSITE-MERLINV2RAY.COM-111827?style=for-the-badge&logo=cloudflare&logoColor=white)](https://merlinv2ray.com/)
[![Research Archive](https://img.shields.io/badge/RESEARCH%20%26%20DOIS-ZENODO%20ARCHIVE-3546DF?style=for-the-badge&logo=zenodo&logoColor=white)](https://dohwanyeo.github.io/MerlinV2Ray/)
[![Software DOI](https://img.shields.io/badge/DOI-10.5281%2Fzenodo.25817912-0284C7?style=for-the-badge)](https://doi.org/10.5281/zenodo.25817912)
[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=for-the-badge&label=RELEASE&color=1D4ED8&logo=github&logoColor=white)](https://github.com/dohwanyeo/MerlinV2Ray/releases/latest)
[![CI Gate](https://img.shields.io/github/actions/workflow/status/dohwanyeo/MerlinV2Ray/ci-release.yml?branch=main&style=for-the-badge&label=CI%205%20GATES&logo=githubactions&logoColor=white)](https://github.com/dohwanyeo/MerlinV2Ray/actions/workflows/ci-release.yml)
[![Xray Core](https://img.shields.io/badge/XRAY%20CORE-V26.11%20%2F%20GO%201.23-0369A1?style=for-the-badge&logo=linux&logoColor=white)](#01-七大平台离线包直链)
[![Private Bin](https://img.shields.io/badge/ISOLATION-PRIVATE%20BIN-047857?style=for-the-badge&logo=gnu-bash&logoColor=white)](#02-三重隔离与防断网门禁架构)
[![Zero Ads](https://img.shields.io/badge/PANEL-ZERO%20REMOTE%20ADS-0F172A?style=for-the-badge)](#02-三重隔离与防断网门禁架构)
[![License: GPL-3.0](https://img.shields.io/badge/LICENSE-GPL--3.0-334155?style=for-the-badge)](LICENSE)

<p>
  <strong>简体中文</strong> · <a href="README.en.md"><strong>English Documentation</strong></a> · <a href="https://merlinv2ray.com/"><strong>🌐 官方网站与 67 机型查包器 (merlinv2ray.com) ↗</strong></a> · <a href="https://dohwanyeo.github.io/MerlinV2Ray/"><strong>📚 系统架构技术报告与 Zenodo DOI 归档 ↗</strong></a>
</p>

<p>
  <a href="#一句话脱敏指令交给桌面-ai-自动装妥">⚡ 一句话 AI 部署</a> ·
  <a href="#00-新手-0-到-3-步照做清单">🧭 0 到 3 步清单</a> ·
  <a href="#01-七大平台离线包直链">📦 7 大平台离线包</a> ·
  <a href="#02-三重隔离与防断网门禁架构">🛡️ 三重隔离与防断网</a> ·
  <a href="#03-节点订阅与自有-vps-服务端方案">🌐 节点与自建配套</a> ·
  <a href="#04-常用运维命令与高频排障问答">❓ 常见问题</a>
</p>

</div>

---

# MerlinV2Ray: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包 (v1.0.15)

为什么很多华硕梅林或官改路由器用户装完第三方透明代理插件后，路由器管理后台开始弹滚动广告，一升级或卸载就把同机其他插件搞崩，甚至出现界面显示“运行中”家里设备却集体断网打不开网页的情况？

根源在于早期社区流传的插件包长期存在三处硬伤：后台面板直接拉取外部 Gist 未转义 HTML 渲染推广横幅；把二进制直接拍进共享 `/koolshare/bin/` 并用通用 `killall` 粗暴杀进程；启动脚本不校验防污染 DNS 子进程是否真正监听端口就直接向 `dnsmasq` 写入 `no-resolv`。

**MerlinV2Ray (`v1.0.15`)** 专为刷入梅林改版与官改固件（含 `/koolshare` 软件中心环境）的路由器打造：**管理面板零远程外联与零轮播广告、私有 `/koolshare/merlinray/bin/` 二进制与 PID 隔离共存、Xray 本地 `7914` DNS 隧道加 `ChinaDNS-NG` 端口与已加载摘要对账及每 2 分钟自愈巡检、单包 `6.16 ~ 7.29 MiB` 轻量落地**，原生支持 `VLESS Reality`、`VMess` 与 `Shadowsocks` 标准 Base64 订阅，覆盖从 `RT-AC68U`（Linux `2.6.36` 老内核）到 `GT-BE98 PRO` / `TUF-BE6500`（Wi-Fi 7）共 **7 大硬件平台、67 条机型目录（63 款华硕与 4 款网件改版固件）**，并附 **4 篇 Zenodo 永久 DOI 归档技术报告**。

---

## 一句话脱敏指令交给桌面 AI 自动装妥

不用自己查路由器 CPU 芯片型号，更无需把路由器密码发进聊天窗口。直接复制下面这句脱敏指令交给电脑上的 **Claude Code、Cursor、Codex、Windsurf 或 WorkBuddy**：

```text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
```

### 路由器 SSH 单行自动识机型安装命令

如果你习惯自己 SSH 登录路由器后台，一行命令即可自动检测 `nvram` 机型、Linux 内核版本与 `/jffs` 可用空间，自动拉取对应平台包完成 `SHA-256` 校验并执行事务级安装：

```sh
# 1. 自动识别路由器芯片与内核，校验 SHA-256 并安装最新纯净版
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. 安装并同步导入 Base64 订阅链接，立即开启 GFWList 透明分流
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://你的订阅地址" --mode gfw

# 3. 保留节点配置，一键回退至指定历史版本
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.1"

# 4. 执行硬件平台、7914 隧道配置一致性与双进程端口确定性体检
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

> [!IMPORTANT]
> **安装前只需确认两项路由器开关**：
> 1. 路由器已刷带**“软件中心 (`/koolshare`)”**的华硕官改或梅林改版固件，且 `/jffs` 分区剩余可用空间不少于 **`15 MiB`**（单包 `6.16 ~ 7.29 MiB`，余量用于升级前完整快照校验）。
> 2. 若使用上方一键 SSH 或桌面 AI 部署，请在路由器后台“系统管理 -> 系统设置”中将 **Enable SSH** 设为 **`LAN Only`（仅局域网）**。若不想开 SSH，也可直接在下方下载对应 `.tar.gz` 包，进“软件中心 -> 离线安装”网页上传。

---

## 00. 新手 0 到 3 步照做清单

不懂路由器芯片架构也能 1 分钟装好，全程只需照做下面 4 小步：

| 步骤 | 你只需要做什么 | MerlinV2Ray 在路由器后台自动完成了什么 |
| :---: | :--- | :--- |
| **第 0 步** | 登录路由器网页后台，确认已有“软件中心”，按需开启 `SSH (LAN Only)` | 准备 `/koolshare` 插件环境，全程仅在局域网内通信，不向公网暴露管理端口 |
| **第 1 步** | 让桌面 AI 执行上方脱敏指令，或在网页“软件中心 -> 离线安装”上传对应 `.tar.gz` 包 | 自动校验芯片架构、内核 ABI 与 JFFS 余量，将核心程序独立写入 `/koolshare/merlinray/bin/` |
| **第 2 步** | 打开软件中心里的 **MerlinV2Ray** 面板，粘贴你的 Base64 订阅链接（或单条 `vless://` / `vmess://` / `ss://` 节点） | 先在 `/tmp` 生成候选配置并跑通 `xray run -test` 语法与密钥预检，预检通过才原子写入正式节点表 |
| **第 3 步** | 选择分流模式（日常推荐 `GFWList 按需分流` 或 `大陆白名单`），点“保存并开启” | 启动 Xray 与 `ChinaDNS-NG` 双核心并通过非僵尸 PID 存活核验后才接管 `dnsmasq` 与 `iptables` 透明转发 |

---

## 01. 七大平台离线包直链

所有离线包统一采用合规的 `merlinray` 模块前缀，安装脚本绝不篡改软件中心 `ks_tar_install.sh` 系统文件，**直接在路由器网页“软件中心 -> 离线安装”上传即可一次通过，不会触发“检测到离线安装包名有非法关键词”拦截报错**。

| 平台标识 | 架构、内核与核心构建 | 目录收录代表机型（与 `data/models.json` 严格一致） | 国内边缘加速直链 |
| :--- | :--- | :--- | :--- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` · Xray `v26.11.9` | RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` · Xray `v26.11.9` | TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TUF-BE6500 | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` · Xray `v26.11.9` | ZenWiFi BD4 | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` · Xray `v26.11.9` | RT-AX89X | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` · Go 1.23 Xray `v25.1.30` | RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2 | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* **67 条完整机型目录交互检索与一键选包器**：<https://merlinv2ray.com/#models>
* **官方校验摘要与正式版本清单**：[`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`md5sum.txt`](https://merlinv2ray.com/dl/latest/md5sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## 02. 三重隔离与防断网门禁架构

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/arch-zh-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/arch-zh-light.svg">
  <img alt="MerlinV2Ray 三重隔离与双进程防断网门禁架构图" src=".github/assets/arch-zh-light.svg" width="100%">
</picture>
</div>

<br>

为什么家用主路由跑透明代理最忌讳“野路子脚本直接改共享目录和 DNS”？因为主路由一旦 DNS 挂死或升级半途失败，全屋电脑、手机和智能家居会瞬间断网。本仓库在架构层做了五项硬隔离：

| 核心工程维度 | 传统第三方改版插件常见做法 | MerlinV2Ray v1.0.15 纯净隔离架构 |
| :--- | :--- | :--- |
| **管理面板纯净度** | 打开面板即异步拉取外部 Gist 或远端脚本渲染机场滚动广告，存在路由器后台 DOM 注入隐患 | `Module_merlinray.asp` 面板 JS **零外部 HTTP 请求、零轮播推广横幅、零遥测上报**（CI Gate 5 硬拦截） |
| **同机插件共存隔离** | 直接往共享 `/koolshare/bin/` 覆盖同名 `xray` 并执行 `killall`，装卸时极易把同机其他插件打挂 | 核心程序完全隔离在 `/koolshare/merlinray/bin/`，仅按私有 PID 文件与 `/proc/<pid>/cmdline` 启停自有进程 |
| **防污染 DNS 防断网** | 不检查 DNS 子进程参数是否报错退出就直接往 `dnsmasq` 写 `no-resolv`，导致后台显示绿灯却全屋断网 | Xray 内置 `127.0.0.1:7914` 隧道对接 `ChinaDNS-NG` TCP 上游，**核对端口监听与进程原子运行记录，守护进程持续故障时仅首次撤除 `no-resolv` 并执行最高 30 分钟指数退避** |
| **数据面防绕过与回落** | 仅重定向 TCP 流量且不接管局域网直连 53 端口，写死公共 DNS 或走 QUIC/IPv6 的客户端直接漏出失败 | 透明数据面面向 IPv4 构建：自动劫持局域网 `br0` 的 `UDP/TCP 53` 至本机 `dnsmasq`、拦截转发链 `853 (DoT)` 与代理目标 `UDP 443 (QUIC)` 迫使平滑回落 TCP，并由 `ChinaDNS-NG -N` 过滤 `AAAA` 记录避免双栈设备直连绕过 |
| **老内核与新旗舰兼容** | 新版 Go 1.24+ 二进制直接打包给 `RT-AC68U` 等 Linux `2.6.36` 老机型，上机即触发内核系统调用崩溃 | `arm` 老平台锁定 **Go 1.23 编译 `Xray v25.1.30`**（官方支持 Linux `2.6.32+`），现代 4.x/5.4 内核平台编译 **`Xray v26.11.9`** |
| **签名更新与不断流容错** | 更新清单无签名校验，订阅删改当前节点时直接强杀进程导致全家断流 | 在线升级先经内置 `RSA-2048` 公钥与 `openssl` 验签再核对 `SHA-256`；订阅更新若原节点移除或重名歧义，**保留当前生效 Xray 连接不断流并标记待重选** |

---

## 03. 节点订阅与自有 VPS 服务端方案

MerlinV2Ray 是运行在路由器本地的纯净透明代理客户端，需配合你自己的节点订阅或自建服务端使用：

* **省心直营订阅方案（无自建服务器）**：可选用 **[Just My Socks](https://justmysocks.store)**（IT7 / 搬瓦工官方直营 CN2 GIA 与香港 CMI 线路，IP 被封后台免费自动更换，主力套餐直接提供 `VLESS Reality` + `Shadowsocks` 标准 Base64 订阅链接，粘贴到面板点同步即可自动跟换新 IP）。
* **自有海外 VPS 标准节点直连**：已有海外服务器的用户，可直接将自建标准 `VLESS Reality`、`VMess AEAD + WebSocket + TLS` 或 `Shadowsocks` 的 `vless://` / `vmess://` / `ss://` 链接粘贴至面板导入（内置严格 TLS 证书核验与配置原子预检）。

### 系统工程技术报告与 Zenodo DOI 学术归档 (`dohwanyeo.github.io/MerlinV2Ray`)

本项目全部核心架构设计均已撰写为正式系统技术报告（作者：`Yeo, Dohwan`，CC BY 4.0，锚定 20 篇 IETF RFC 与系统文献，详见仓库 [`CITATION.cff`](CITATION.cff)）：

| 报告编号 | 技术报告标题 | Zenodo 永久 DOI | 全文与 PDF |
| :--- | :--- | :--- | :--- |
| **`TR-2026-01`** | 嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构 | [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/research/split-horizon-dns-tcp-tunnel/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/research/split-horizon-dns-tcp-tunnel/paper.pdf) |
| **`TR-2026-02`** | 面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵 | [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/research/kernel-abi-hardware-compatibility-matrix/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/research/kernel-abi-hardware-compatibility-matrix/paper.pdf) |
| **`TR-2026-03`** | 路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制 | [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/research/transactional-jffs-upgrade-isolation/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/research/transactional-jffs-upgrade-isolation/paper.pdf) |
| **`TR-2026-04`** | 面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证 | [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968) | [HTML](https://dohwanyeo.github.io/MerlinV2Ray/research/reality-tls-transparent-gateway-verification/) · [PDF](https://dohwanyeo.github.io/MerlinV2Ray/research/reality-tls-transparent-gateway-verification/paper.pdf) |

* **[学术研究门户与 20 篇核验参考文献总表](https://dohwanyeo.github.io/MerlinV2Ray/)**
* **[`::ILANG::v5.0::ENGINEERING_BOOK` 路由器局域网 SSH 脱敏自动化交付协议 (`BOOK.md` v1.0.15)](https://dohwanyeo.github.io/MerlinV2Ray/ai/)**
* **[公开只读 Streamable HTTP MCP 查包服务 (`merlinv2ray.com/mcp`)](https://merlinv2ray.com/ai/)**：支持 AI 编程助手免认证调用 `merlinv2ray_match_router`、`merlinv2ray_package_manifest` 与 `merlinv2ray_search_docs` 核验 67 款机型与 `v1.0.15` 安装包 `SHA-256` 摘要（软件版本 DOI：[`10.5281/zenodo.25817912`](https://doi.org/10.5281/zenodo.25817912)，概念总 DOI：[`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)）。

---

## 04. 常用运维命令与高频排障问答

### 路由器 SSH 运维与诊断命令速查

| 路由器终端命令 | 功能说明 |
| :--- | :--- |
| `curl -4fsSL https://merlinv2ray.com/sh \| sh -s -- --doctor` | 输出机型架构、JFFS 余量、私有二进制状态、`XRAY_PID`、`CDNS_PID`、配置校验与 `HEALTHY=1` 总体结论 |
| `/bin/sh /koolshare/scripts/mr_status.sh probe check_net` | 实时输出双进程运行态以及国内直连与海外代理出口连通探测 JSON |
| `/bin/sh /koolshare/scripts/mr_sub.sh sync` | 拉取最新订阅并在 `/tmp` 完成 `xray run -test` 原子预检与无感热重载 |
| `/bin/sh /koolshare/scripts/mr_config.sh restart` | 重新校验并重启 Xray 与 ChinaDNS-NG 双进程、防火墙 `MERLINRAY` 链与 `dnsmasq` 分流规则 |
| `/bin/sh /koolshare/scripts/mr_config.sh stop` | 立即停用透明代理，清空 `MERLINRAY` 转发链并恢复路由器原厂直连 DNS |
| `curl -4fsSL https://merlinv2ray.com/sh \| sh -s -- --rollback 1.0.0` | 保留当前节点与订阅设置，安全回退到指定历史不可变版本 |
| `curl -4fsSL https://merlinv2ray.com/sh \| sh -s -- --uninstall` | 彻底卸载 MerlinV2Ray 私有目录与配置键值，完全保留同机其他插件共享程序 |

### 高频问题折叠解答 (点击展开)

<details>
<summary><strong>1. 为什么以前装某些离线包提示“检测到离线安装包名有非法关键词”，装 MerlinV2Ray 不会报错？</strong></summary>
<br>

酷友社（KoolCenter / KoolShare）软件中心的 `ks_tar_install.sh` 内置了针对特定旧插件包名的过滤规则。MerlinV2Ray 全部 7 个平台安装包均采用干净合规的 `merlinray_<platform>.tar.gz` 模块命名与标准目录契约，无需删改路由器系统脚本，直接在网页“软件中心 -> 离线安装”上传即可一次通过。

</details>

<details>
<summary><strong>2. 经典老机型 RT-AC68U / RT-AC88U / RT-AC5300（384/386 固件 Linux 2.6.36 内核）能正常跑吗？</strong></summary>
<br>

可以。Go 1.24 及更新编译器编译出的二进制最低要求 Linux 3.2 内核，直接放到 `2.6.36` 老内核路由器上会崩溃。为此本仓库在 CI 构建流水线中专门为 `merlinray_arm.tar.gz` 独立锁定 **Go 1.23 工具链编译 `Xray v25.1.30`**（符合 Go 官方 Linux `2.6.32+` 内核兼容要求，同样完整支持 `VLESS Reality`、`VMess` 与 `Shadowsocks`），并在 QEMU 下逐包实跑通过。

</details>

<details>
<summary><strong>3. 路由器上原本装了其他插件，安装或卸载 MerlinV2Ray 会不会冲突误删？</strong></summary>
<br>

不会。`v1.0.15` 将 `xray` 与 `chinadns-ng` 100% 放置在插件私有目录 `/koolshare/merlinray/bin/` 下，不向共享 `/koolshare/bin/` 写入任何文件；进程启停严格读取自有 PID 文件并核对 `/proc/<pid>/cmdline` 路径归属，全仓脚本零 `killall` 调用，安装、跨代升级、重启与卸载均不会误伤同机共存插件。

</details>

<details>
<summary><strong>4. 路由器 `/jffs` 分区空间只剩几 MB 装不进去怎么办？</strong></summary>
<br>

<!-- FAQ4_DIST_SIZE_START -->
MerlinV2Ray 七大平台单包体积约为 `6.16 ~ 7.29 MiB`，安装脚本自带 JFFS 空间动态核算预检。考虑到升级事务需先建立校验快照再原子替换旧二进制，建议保留不少于 `15 MiB` 可用空间。若老机型（如部分 `RT-AX56U` 早期固件）`/jffs` 剩余不足，可在软件中心卸载不再使用的闲置大体积插件后再安装。
<!-- FAQ4_DIST_SIZE_END -->

</details>

<details>
<summary><strong>5. 如何在 Linux 环境复现本仓库的自动化验证门禁与状态矩阵？</strong></summary>
<br>

本仓库内置从静态契约、跨架构真二进制回环解析、BusyBox `ash` 历史包升级与 33 组故障注入沙箱，到 7,776 例笛卡尔积不变量状态矩阵的完整测试套件：

```sh
MerlinV2Ray/
├── CITATION.cff / .zenodo.json   # 学术引用元数据与 Zenodo 26 条关联标识符图谱
├── books/BOOK.md                 # 正规 ::ILANG::v5.0 路由器自动化工程书 (v1.0.15)
├── skills/merlinv2ray/SKILL.md   # Agent Skills 自动发现清单 (v1.0.15)
├── data/models.json              # 67 条梅林与改版固件机型目录 (63 华硕 + 4 网件改版)
├── data/research_reports.json    # 4 篇 Zenodo DOI 系统工程技术报告与核验文献库
├── sh/install.sh                 # 路由器 SSH 单行自动识机型安装、7914 对账体检与回退脚本 (/sh)
├── plugin/merlinray/             # 路由器插件源码 (清单核验 install.sh / 私有 bin 隔离 / watchdog)
├── scripts/build_packages.sh     # 分级构建 Go 1.23 (arm 2.6) 与 Go 1.27 (现代内核) 7 平台离线包
├── tests/                        # 五道门禁、三命名空间数据面测试与 7,776 例状态矩阵
└── site/                         # Astro 学术归档门户 + 双语查包官网 + Cloudflare cf CLI Worker
```

在 Ubuntu / Debian 环境中顺序执行即可完整复现：

```sh
python3 tests/run_all_gates.py
bash scripts/build_packages.sh
python3 tests/run_all_gates.py --with-dist
bash tests/qemu_elf_gate.sh
bash tests/sandbox_ash_e2e.sh
bash tests/lan_dataplane_p2.sh
bash tests/state_matrix.sh --full
```

</details>

<details>
<summary><strong>6. 为什么开启 `chn` 或 `global` 模式后解析不到 IPv6 `AAAA` 记录，数据面支持哪些协议与防绕过规则？</strong></summary>
<br>

MerlinV2Ray 当前透明代理数据面仅接管 IPv4 流量（`iptables -t nat` 与 `filter` 表）。为防止双栈局域网客户端拿到 `AAAA` 地址后绕过路由器 IPv4 代理隧道直连泄漏，`ChinaDNS-NG` 默认启用无参数 `-N` 选项：在 `chn` 与 `global` 模式下全网过滤全部 `AAAA` 应答，在 `gfw` 模式下过滤分流列表域名的 `AAAA` 应答。防火墙同时将局域网网桥 `br0` 入站的 `UDP/TCP 53` 请求自动重定向至本机 `dnsmasq`，并在 `FORWARD` 链拦截非白名单目的的 `853 (DoT)` 与代理目标的 `UDP 443 (QUIC)` 流量，迫使浏览器回落至受代理接管的 IPv4 `TCP 443`。若终端在浏览器内开启了应用层加密 `DoH (HTTPS DNS)`，仍建议关闭浏览器独立安全 DNS 以遵循路由器分流策略。

</details>

<details>
<summary><strong>7. 为什么开启安卓“私人 DNS”严格模式或安装 iOS 加密 DNS 描述文件的设备会断网，如何放行自有 DoT 服务器？</strong></summary>
<br>

为防止客户端绕过路由器防污染分流与 `mr_gfwlist` 集合填充，`MERLINRAY_FWD` 转发链默认对非 `mr_whitelist` 白名单目的的 `TCP/UDP 853 (DoT)` 返回拒绝（`REJECT`）。处于“自动”模式的设备收到拒绝后会立即回落至路由器接管的 `53` 端口正常上网；但安卓“私人 DNS”指定主机名严格模式与 iOS 加密 DoT 描述文件在协议设计上禁止回落明文 DNS，因此会直接表现为无法解析断网。若需兼容此类设备，可将手机私人 DNS 改回“自动 / 关闭”，或在路由器 SSH 将你自有的可信 DoT 服务器 IP 加入持久化白名单放行：

```sh
dbus set mr_custom_whitelist="你的DoT服务器IP/32"
/bin/sh /koolshare/scripts/mr_config.sh nat
```

（多个 IP 或网段可用英文逗号分隔；临时测试也可直接运行 `ipset add mr_whitelist 你的DoT服务器IP/32 -exist`。）

</details>

---

## 隐私与零默认遥测说明

插件默认零后台遥测；仅交互式 SSH 终端安装中止时提供可选的 8 字段脱敏错误码上报（默认 `N` 关闭，支持 `--no-report` 或 `MV2R_NO_REPORT=1` 永久关闭），详见 [docs/PRIVACY.md](docs/PRIVACY.md)。

---

遇到安装故障或申报未收录新机型？请通过 [结构化故障与新机型表单](https://github.com/dohwanyeo/MerlinV2Ray/issues/new/choose) 提交脱敏 `--doctor` 输出。

---

## 开源许可

本项目基于 [GNU General Public License v3.0](LICENSE) 开源发布，全部打包脚本、路由器事务控制源码与五道自动化门禁均公开透明可审计。
