# MerlinV2Ray: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包 (v1.0.1)

![MerlinV2Ray Clean Router Architecture](https://merlinv2ray.com/og.png)

[![Release](https://img.shields.io/github/v/release/dohwanyeo/MerlinV2Ray?style=flat-square&color=181d27)](https://github.com/dohwanyeo/MerlinV2Ray/releases)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-2563eb?style=flat-square)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-7%20Router%20Targets-059669?style=flat-square)](https://merlinv2ray.com/#packages)
[![Zero Ads](https://img.shields.io/badge/Router%20Panel-Zero%20Remote%20Ads-181d27?style=flat-square)](https://merlinv2ray.com/)

**简体中文** | **[English Documentation](README.en.md)** | **[官网与机型查包器 (merlinv2ray.com)](https://merlinv2ray.com/)** | **[伴生工程文档站](https://dohwanyeo.github.io/MerlinV2Ray/)**

**MerlinV2Ray (`v1.0.1`)** 面向刷入梅林改版固件与官改固件（带 `/koolshare` 软件中心环境）的路由器，提供一套**插件管理面板零滚动广告、零远程 Gist 未转义 HTML 注入、私有目录隔离不伤共存插件、单包 5.5 至 7.3 MiB** 的纯净 V2Ray / Xray 透明代理离线安装包。

核心程序完全隔离在 `/koolshare/merlinray/bin/` 私有目录下，通过 Xray 本地加密 DNS 隧道（`127.0.0.1:7914`）对接 `chinadns-ng` TCP 上游，双进程原子验活通过后才切换 `dnsmasq`；原生解析 `VLESS Reality`、`VMess` 与 `Shadowsocks` 标准 Base64 订阅，收录 **7 大硬件平台共 67 条机型目录（63 款华硕与 4 款网件改版固件）**。

---

## 一句话脱敏指令交给桌面 AI 自动装妥（推荐）

无需自己查芯片架构或把密码贴进聊天框。直接复制下面这句话发给电脑上的 **Claude Code、Cursor、Codex 或 WorkBuddy**：

```text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
```

### 路由器 SSH 单行自动识机型命令

如果你习惯自己登路由器 SSH，一行命令自动检测 `nvram` 机型、Linux 内核与 JFFS 可用空间（建议可用余量不少于 `10 MiB`），拉取对应平台包完成 `SHA-256` 校验并事务安装：

```sh
# 1. 仅安装最新纯净版插件
curl -4fsSL https://merlinv2ray.com/sh | sh

# 2. 安装并同步导入 Base64 订阅开启 GFWList 透明分流
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://你的订阅地址" --mode gfw

# 3. 保配置安全回退至指定历史不可变版本
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback "1.0.0"

# 4. 查看硬件平台识别与双进程（Xray + ChinaDNS-NG）运行体检输出
curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor
```

---

## 七大平台离线包直链（与 `data/models.json` 同源对齐）

所有离线包统一采用 `merlinray` 模块前缀且安装脚本不篡改软件中心系统文件，**直接在路由器网页“软件中心 -> 离线安装”上传即可一次通过，不会触发“检测到离线安装包名有非法关键词”报错**。

| 平台标识 | 架构、内核与核心构建 | 目录收录代表机型（与 `data/models.json` 严格一致） | 国内边缘加速直链 |
| --- | --- | --- | --- |
| `hnd_v8` | `aarch64` · Linux `4.1 / 4.19` · Xray `v26.11.9` | RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U | [merlinray_hnd_v8.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz) |
| `hnd` | `armv7l` · Linux `4.1 / 4.19` · Xray `v26.11.9` | TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U | [merlinray_hnd.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz) |
| `mtk` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X | [merlinray_mtk.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz) |
| `ipq64` | `aarch64` · Linux `5.4` · Xray `v26.11.9` | TUF-BE6500 | [merlinray_ipq64.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz) |
| `ipq32` | `armv7l` · Linux `5.4` · Xray `v26.11.9` | ZenWiFi BD4 | [merlinray_ipq32.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz) |
| `qca` | `armv7l` · Linux `4.4` · Xray `v26.11.9` | RT-AX89X | [merlinray_qca.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz) |
| `arm` | `armv7l` · Linux `2.6.36` · Go 1.23 Xray `v25.1.30` | RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2 | [merlinray_arm.tar.gz](https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz) |

* 完整 67 条机型目录实时检索选包表：<https://merlinv2ray.com/#models>
* 最新版本与全平台校验摘要：[`sha256sum.txt`](https://merlinv2ray.com/dl/latest/sha256sum.txt) · [`version.json`](https://merlinv2ray.com/dl/version.json)

---

## v1.0.1 核心特性与安全架构

1. **路由器面板零远程外联与零轮播广告**：管理面板 (`Module_merlinray.asp`) 不向任何外部 Gist 或广告接口发起请求，杜绝已登录路由器后台执行远程未转义 HTML 的安全风险。
2. **私有二进制与 PID 隔离共存**：全部核心二进制独立置于 `/koolshare/merlinray/bin/`，进程生命周期通过私有 PID 文件与 `/proc/<pid>/cmdline` 路径核验启停，绝不覆盖 `/koolshare/bin/` 共享文件或误杀其他插件进程。
3. **Xray 本地 DNS 隧道 + ChinaDNS-NG 双进程验活**：通过本机 `127.0.0.1:7914` 隧道承接 `chinadns-ng -t tcp://127.0.0.1#7914` 防污染查询，双进程全部存活通过后才改写 `dnsmasq`，启动异常自动回滚原厂直连 DNS。
4. **Linux 2.6.36 老内核与现代内核分级编译**：`arm` 老机型使用 Go 1.23 编译 `Xray v25.1.30` 满足官方 Linux 2.6.32+ 内核下限（压缩包约 5.6 MiB），现代 4.x / 5.4 内核平台使用 `Xray v26.11.9`（约 7.2 MiB）。
5. **事务级安装、原子订阅预检与七包真二进制 CI 门禁**：候选订阅先在 `/tmp` 通过 `xray run -test` 再入库，重载失败自动回退并支持同订阅重试；CI 直接解包 7 个成品 `.tar.gz` 在 QEMU 下逐包实跑 `chinadns-ng` 与 `xray` 并执行 6 项故障注入回归。

---

## 节点订阅与自有 VPS 服务端配套

* **没有现成节点（直营省心方案）**：可选用 **[Just My Socks](https://justmysocks.store)**（IT7 / 搬瓦工直营 CN2 GIA / 香港 CMI 线路，IP 被封后台免费自动更换，主力线路支持 `VLESS Reality` Base64 订阅）。
* **已有海外 VPS（同账号开源姊妹项目）**：使用 **[v2ray.now](https://v2ray.now/)**（仓库 [`dohwanyeo/V2Ray`](https://github.com/dohwanyeo/V2Ray)）复制一句话让桌面 AI 自动部署 TLS 伪装服务端与 Cloudflare 10 秒救活通道。

---

## 仓库目录结构与本地验证

```text
MerlinV2Ray/
├── books/BOOK.md                 # 正规 ::ILANG::v5.0::ENGINEERING_BOOK v1.0.1 路由器自动化工程书
├── skills/merlinv2ray/SKILL.md   # Agent Skills 发现规范文件 (v1.0.1)
├── data/models.json              # 67 条梅林与改版固件机型目录 (63 华硕 + 4 网件改版)
├── sh/install.sh                 # 路由器 SSH 单行自动识机型安装、双进程体检与回退脚本 (/sh)
├── plugin/merlinray/             # 路由器插件源码 (事务 install.sh / 私有 bin 隔离 / scripts / webs)
├── scripts/build_packages.sh     # 分级构建 Go 1.23 (arm 2.6) 与 Go 1.27 (现代内核) 7 平台离线包
├── tests/                        # 七包真二进制 QEMU 门禁与 6 项故障注入沙箱门禁
└── site/                         # Astro 双语官网 + Cloudflare cf CLI 边缘加速 Worker
```

在本地或 Linux CI 运行全套验证门禁：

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
