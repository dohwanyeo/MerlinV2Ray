import modelsData from "../../../data/models.json";

export interface RouterModel {
  model: string;
  firmware: string;
  cpu: string;
  arch: string;
  kernel: string;
  platform: string;
  package: string;
}

export const ROUTER_MODELS: RouterModel[] = modelsData as RouterModel[];

function modelsForPlatform(plat: string, limit = 7): string {
  return ROUTER_MODELS.filter((m) => m.platform === plat)
    .slice(0, limit)
    .map((m) => m.model)
    .join(" / ");
}

export const PLATFORMS = [
  {
    id: "hnd_v8",
    pkg: "merlinray_hnd_v8.tar.gz",
    arch: "aarch64 (Broadcom ARMv8 64-bit · Xray v26.11.9)",
    kernel: "Linux 4.1 / 4.19",
    examplesZh: modelsForPlatform("hnd_v8", 8),
    examplesEn: modelsForPlatform("hnd_v8", 8),
  },
  {
    id: "hnd",
    pkg: "merlinray_hnd.tar.gz",
    arch: "armv7l (Broadcom ARMv7 32-bit · Xray v26.11.9)",
    kernel: "Linux 4.1 / 4.19",
    examplesZh: modelsForPlatform("hnd", 8),
    examplesEn: modelsForPlatform("hnd", 8),
  },
  {
    id: "mtk",
    pkg: "merlinray_mtk.tar.gz",
    arch: "aarch64 (MediaTek Filogic 64-bit · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("mtk", 6),
    examplesEn: modelsForPlatform("mtk", 6),
  },
  {
    id: "ipq64",
    pkg: "merlinray_ipq64.tar.gz",
    arch: "aarch64 (Qualcomm Wi-Fi 7 64-bit · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("ipq64", 6),
    examplesEn: modelsForPlatform("ipq64", 6),
  },
  {
    id: "ipq32",
    pkg: "merlinray_ipq32.tar.gz",
    arch: "armv7l (Qualcomm Wi-Fi 7 32-bit · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("ipq32", 6),
    examplesEn: modelsForPlatform("ipq32", 6),
  },
  {
    id: "qca",
    pkg: "merlinray_qca.tar.gz",
    arch: "armv7l (Qualcomm IPQ8074 32-bit ABI · Xray v26.11.9)",
    kernel: "Linux 4.4",
    examplesZh: modelsForPlatform("qca", 6),
    examplesEn: modelsForPlatform("qca", 6),
  },
  {
    id: "arm",
    pkg: "merlinray_arm.tar.gz",
    arch: "armv7l (BCM4708/4709 · Go 1.23 Xray v25.1.30 Linux 2.6 ABI)",
    kernel: "Linux 2.6.36",
    examplesZh: modelsForPlatform("arm", 6),
    examplesEn: modelsForPlatform("arm", 6),
  },
];

export const COPY = {
  zh: {
    htmlLang: "zh-CN",
    metaTitle: "MerlinV2Ray: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包 (VLESS Reality)",
    metaDesc: "面向梅林改版与官改软件中心路由器的零后台广告 V2Ray / Xray 透明代理插件。单包 6.11 至 7.23 MiB 免改脚本直传安装，私有目录隔离不伤共存插件，覆盖 7 大硬件平台 67 款机型目录，附 4 篇 Zenodo DOI 系统架构技术报告。",
    aiMetaTitle: "MerlinV2Ray v1.0.2 AI 自动部署工程书与 Agent Skill 规范 | 梅林路由器 SSH 交付",
    aiMetaDesc: "复制一句脱敏指令让 Claude Code、Cursor、Codex 或 WorkBuddy 复用本地 SSH 凭据自动识别路由器芯片架构与内核，完成 MerlinV2Ray v1.0.2 私有目录安装、7914 隧道配置一致性体检与版本回退。",
    researchMetaTitle: "MerlinV2Ray 系统工程技术报告与 Zenodo DOI 学术文献归档 (TR-2026-01 至 TR-2026-04)",
    researchMetaDesc: "收录嵌入式 Linux 网关分域防污染 DNS 本地 TCP 隧道、67 款梅林路由器跨代内核 ELF ABI 矩阵、JFFS2 闪存事务升级回滚与 VLESS Reality 五道自动化门禁验证的 4 篇正式技术报告（附 Zenodo DOI 与 PDF）。",
    navHome: "首页",
    navModels: "机型查包",
    navPackages: "离线包下载",
    navResearch: "学术报告",
    navAi: "AI 工程书",
    navGithub: "GitHub",
    navLangLabel: "English",
    heroEyebrow: "MERLINV2RAY v1.0.2 · 纯净开源 GPL-3.0 · 7 大平台私有隔离与 ZENODO DOI 归档",
    heroTitle: "华硕与梅林改版路由器的纯净 V2Ray 透明代理插件。",
    heroSub: "路由器插件面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离、Xray 7914 隧道加 ChinaDNS-NG 端口验活与每 2 分钟自愈巡检，单包 6.11 至 7.23 MiB 免改软件中心脚本直接上传即可安装。",
    promptLabel: "推荐方式：复制这一句脱敏指令发给桌面 AI（Claude Code / Cursor / Codex / WorkBuddy）",
    promptText: "帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。",
    sshLabel: "或者你自己进路由器 SSH 执行单行自动识机型安装命令：",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "复制指令",
    copiedBtn: "已复制",
    stats: [
      { num: "0", label: "路由器插件后台外联与远程广告请求" },
      { num: "6.11~7.23 MiB", label: "单包实测体积（建议可用 JFFS ≥ 15 MiB）" },
      { num: "7 平台", label: "含 Go 1.23 老 2.6 内核专版至 Wi-Fi 7" },
      { num: "67 条", label: "已收录机型目录（63 华硕 + 4 网件改版）" },
    ],
    selectorEyebrow: "01 / 机型精准选包器",
    selectorTitle: "输入你的路由器型号，秒查匹配架构离线包。",
    selectorNote: "目录基于同源 data/models.json 收录 63 款华硕与 4 款网件梅林改版固件机型硬件映射。不再纠结 full 与 lite，输入型号（如 AX86U、GT-AX6000、BE88U、TX-AX6000、AC68U）即可直下对应离线包。",
    searchPlaceholder: "输入型号筛选，例如 AX86U、GT-AX6000、BE88U、TX-AX6000、AC68U...",
    colModel: "路由器型号",
    colFw: "适用改版固件环境",
    colHardware: "芯片 / 架构 / 内核",
    colPkg: "匹配离线安装包（国内边缘直连）",
    dlBtn: "下载离线包",
    pkgEyebrow: "02 / 七大平台离线包直下",
    pkgTitle: "软件中心免改脚本直传，国内免翻加速下载。",
    pkgNote: "离线包采用 merlinray 模块命名且安装脚本零篡改软件中心文件，新旧两代软件中心直接上传均不触发非法关键词拦截；CI 发版工作流严格阻断重复标签覆盖，确保各历史版本归档与 SHA-256 清单稳定可复核。",
    auditEyebrow: "03 / 为什么重新做一套干净版本",
    auditTitle: "家庭网关后台不该变成第三方远程广告牌。",
    auditIntro: "路由器握着全屋所有设备的流量入口。我们把核心程序彻底收进插件私有目录，用事务级快照与端口摘要对账守护原厂 DNS 与共存插件安全。",
    audits: [
      {
        title: "插件后台零远程 Gist 注入",
        text: "旧式插件每次打开路由器后台都会外联拉取远程 JSON 并把未转义 HTML 插入管理页 DOM；MerlinV2Ray 路由器面板外部请求恒为 0。",
      },
      {
        title: "私有目录与 PID 句柄共存隔离",
        text: "核心程序独立存放在 /koolshare/merlinray/bin 并通过私有 PID 文件加 /proc 路径核验启停，绝不覆盖 /koolshare/bin 共享文件或误杀其他插件进程。",
      },
      {
        title: "7914 隧道对账与巡检防断网",
        text: "Xray 本地 7914 DNS 隧道对接 ChinaDNS-NG TCP 上游，强制核验端口监听与已加载配置摘要；进程异常崩溃时每 2 分钟巡检自动撤除 no-resolv 恢复直连。",
      },
      {
        title: "Linux 2.6 老内核至 Wi-Fi 7 分级适配",
        text: "arm 老机型采用 Go 1.23 编译 Xray v25.1.30 满足 Linux 2.6.32+ 内核下限，现代 4.x 与 5.4 内核平台采用 Xray v26.11.9，单包 6.11 至 7.23 MiB。",
      },
      {
        title: "变更前清单核验与同分区回滚",
        text: "升级前先对全部旧文件生成 SHA-256 清单再停机写盘，任一环节失败在同分区暂存区完成全量摘要核验后原子换回旧版，杜绝半损坏丢数。",
      },
      {
        title: "QEMU 真回环与 11 项故障注入门禁",
        text: "CI 在 QEMU 下对全部 7 个离线包实跑 7913 至 7914 DNS 回环查询，并拉取真实历史发版包完成跨代升级迁移与 11 项故障注入回归。",
      },
    ],
    nodeEyebrow: "04 / 节点与服务端配套方案",
    nodeTitle: "还没有可用订阅，或者想自己搭服务端？",
    nodeIntro: "插件本身完全免费开源且不绑定任何节点商。根据你手里有没有 VPS，只有下面两条干净省心的路线：",
    jmsBadge: "搬瓦工直营现成订阅 · 推荐无 VPS 用户",
    jmsTitle: "Just My Socks (IT7 / 搬瓦工直营)",
    jmsText: "采用 CN2 GIA 与香港 CMI 线路，IP 被封系统后台免费自动更换新 IP，主力线路已升级 VLESS Reality 协议。购买后把后台 Base64 订阅链接贴进 MerlinV2Ray 并开启定时同步，上游换 IP 自动原子预检热切。",
    jmsCta: "前往 Just My Socks 查看套餐",
    v2Badge: "同账号开源姊妹项目 · 适合已有 VPS 玩家",
    v2Title: "v2ray.now 一句话自建服务端",
    v2Text: "如果你手里已经有海外 VPS，直接用同账号下的开源姊妹项目 v2ray.now，复制一句话让桌面 AI 自动配好 TLS 伪装服务端与 Cloudflare 10 秒救活通道，生成的节点链接可直接导入本路由器插件。",
    v2Cta: "打开 v2ray.now 自建服务端",
    researchEyebrow: "05 / 系统架构技术报告与 ZENODO DOI",
    researchTitle: "经过 DOI 永久归档与文献引用锚定的四篇技术报告。",
    researchIntro: "全部关键架构决策（7913/7914 分域 DNS TCP 隧道、Linux 2.6.36 至 5.4 双工具链 ABI 边界、JFFS2 闪存预写式快照回滚与五道 QEMU 门禁）均已整理为独立技术报告并在 Zenodo 永久签发 DOI。",
    faqEyebrow: "06 / 常见问题",
    faqTitle: "安装前必看的四个关键问题。",
    faqs: [
      {
        q: "原版华硕固件或原版英文 RMerl 固件可以直接装吗？",
        a: "本插件面向带有软件中心（存在 /koolshare 目录与 /usr/bin/skipd 服务）的梅林改版固件与官改固件。无软件中心环境的原厂固件需先刷入对应改版固件；目录收录 63 款华硕与 4 款网件改版机型硬件参数供对照。",
      },
      {
        q: "路由器上已经装了其他插件，安装或从旧版升级会覆盖它们的 xray 吗？",
        a: "不会。所有二进制完全隔离在 /koolshare/merlinray/bin 私有目录，升级与启停仅匹配 /koolshare/merlinray/ 专属命令行与私有 PID，绝不触碰 /koolshare/bin 下的任何第三方共享文件或进程。",
      },
      {
        q: "小闪存老机型安装或升级前需要留多少 JFFS 可用空间？",
        a: "7 个平台压缩包实测体积为 6.11 至 7.23 MiB（arm 老内核专版 6.11 MiB，现代平台 6.99 至 7.23 MiB）。考虑到事务升级需暂存完整备份快照，建议 /jffs 分区预留不少于 15 MiB 可用空间。",
      },
      {
        q: "如果 DNS 子进程启动后异常崩溃或卸载插件，会导致家里断网吗？",
        a: "不会。启动前强制校验双进程端口监听与 7914 配置摘要；运行期若进程意外崩溃，每 2 分钟定时巡检若单次自愈未过会自动撤除 no-resolv 恢复宽带直连 DNS；卸载脚本对称清空全部 MERLINRAY 规则链与钩子。",
      },
    ],
    footerNote: "MerlinV2Ray v1.0.2 遵循 GPL-3.0 开源协议发布；技术报告遵循 CC BY 4.0 归档于 Zenodo，路由器管理面板零遥测、零远程广告请求。",
  },
  en: {
    htmlLang: "en",
    metaTitle: "MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers",
    metaDesc: "Zero-ad V2Ray / Xray transparent proxy plugin for Asuswrt-Merlin and KoolCenter routers. 6.11 to 7.23 MiB single package across 7 platforms with private /koolshare/merlinray/bin isolation, 7914 DNS tunnel reconciliation, and 4 Zenodo DOI technical reports.",
    aiMetaTitle: "MerlinV2Ray v1.0.2 AI Engineering Book & Agent Skill | Safe Router SSH Delivery",
    aiMetaDesc: "Copy one credential-safe prompt for Claude Code, Cursor, or Codex to detect your router SoC, kernel, and JFFS free space over local SSH, deploy MerlinV2Ray v1.0.2, verify Xray + ChinaDNS-NG 7914 tunnel health, or roll back cleanly.",
    researchMetaTitle: "MerlinV2Ray Systems Technical Reports & Zenodo DOI Archive (TR-2026-01 to TR-2026-04)",
    researchMetaDesc: "Peer-citable systems engineering technical reports on split-horizon UDP-to-TCP router DNS tunnels, 67-model Linux 2.6.36 to 5.4 ELF ABI matrices, transactional JFFS2 flash rollback, and QEMU five-gate verification (with Zenodo DOIs and PDFs).",
    navHome: "Overview",
    navModels: "Router Lookup",
    navPackages: "Packages",
    navResearch: "Research",
    navAi: "AI Book",
    navGithub: "GitHub",
    navLangLabel: "简体中文",
    heroEyebrow: "MERLINV2RAY v1.0.2 · CLEAN GPL-3.0 OPEN SOURCE · 7 TARGETS & ZENODO DOI ARCHIVE",
    heroTitle: "Clean, ad-free V2Ray & Xray transparent proxy for Merlin routers.",
    heroSub: "Zero router-panel ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS health gates, a 2-minute fail-open watchdog, and 6.11 to 7.23 MiB packages across 67 router directory entries.",
    promptLabel: "Recommended: Copy one credential-safe prompt to your desktop AI (Claude Code / Cursor / Codex)",
    promptText: "Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.",
    sshLabel: "Or run the one-line auto-detecting installer directly inside router SSH:",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "Copy",
    copiedBtn: "Copied",
    stats: [
      { num: "0", label: "Router-panel external or ad requests" },
      { num: "6.11~7.23 MiB", label: "Package size (≥ 15 MiB free JFFS advised)" },
      { num: "7 Targets", label: "Go 1.23 Linux 2.6 ARM up to Wi-Fi 7" },
      { num: "67 Entries", label: "Directory (63 Asus + 4 Netgear ports)" },
    ],
    selectorEyebrow: "01 / ROUTER PACKAGE MATCHER",
    selectorTitle: "Match the offline tarball from the 67-entry hardware directory.",
    selectorNote: "Generated from data/models.json covering 63 Asus models and 4 Netgear KoolCenter-ported models by SoC, ABI, and kernel. Filter by model name (e.g. AX86U, GT-AX6000, BE88U, TX-AX6000, AC68U) to grab the verified tarball.",
    searchPlaceholder: "Filter by router model, e.g. AX86U, GT-AX6000, BE88U, TX-AX6000, AC68U...",
    colModel: "Router Model",
    colFw: "Modified Firmware Target",
    colHardware: "SoC / ABI / Kernel",
    colPkg: "Matched Offline Tarball (Edge Mirror)",
    dlBtn: "Download .tar.gz",
    pkgEyebrow: "02 / 7-PLATFORM DIRECT DOWNLOADS",
    pkgTitle: "Direct WebUI upload without software-center keyword blocks.",
    pkgNote: "Named merlinray with zero Software Center script tampering, passing legacy and modern KoolCenter offline upload checks. CI blocks duplicate-tag clobbering so published versioned archives and SHA-256 manifests remain byte-consistent.",
    auditEyebrow: "03 / WHY A CLEAN REBUILD",
    auditTitle: "Your home gateway UI should never execute remote ad HTML.",
    auditIntro: "Your router sits in front of every device on your LAN. We isolate binaries privately, reconcile loaded DNS tunnel configs by SHA-256, and guard LAN resolution with a fail-open watchdog.",
    audits: [
      {
        title: "Zero Router-Panel Gist Injection",
        text: "Legacy plugins fetch remote JSON Gists and append raw HTML straight into your authenticated router WebUI. MerlinV2Ray's router panel makes zero external HTTP calls.",
      },
      {
        title: "Private Binary & PID Coexistence",
        text: "Binaries install strictly inside /koolshare/merlinray/bin and stop via owned PID files verified against /proc/<pid>/cmdline, never overwriting /koolshare/bin or killing other plugins.",
      },
      {
        title: "7914 DNS Reconciliation & Watchdog",
        text: "Xray's loopback DNS tunnel (127.0.0.1:7914) feeds ChinaDNS-NG over TCP with SHA-256 loaded-config checks and a 2-minute watchdog that strips no-resolv upon persistent daemon crash.",
      },
      {
        title: "Linux 2.6.36 to Wi-Fi 7 Kernel ABI Fit",
        text: "The arm package compiles Xray v25.1.30 with Go 1.23 for official Linux 2.6.32+ kernel compatibility, while Linux 4.x/5.4 targets ship Xray v26.11.9 (6.11 to 7.23 MiB).",
      },
      {
        title: "Manifest-Verified Staged Rollback",
        text: "Upgrades hash all existing files into manifest.tsv before stopping daemons and stage restores on the same filesystem, preventing partial-write corruption or data loss.",
      },
      {
        title: "QEMU Loopback & 11 Fault-Injection CI Gates",
        text: "CI executes live UDP 7913 to TCP 7914 DNS queries across all 7 packaged tarballs under QEMU and runs real v1.0.0/v1.0.1 historical migration plus 11 fault-injection regressions.",
      },
    ],
    nodeEyebrow: "04 / SUBSCRIPTION & SERVER ECOSYSTEM",
    nodeTitle: "Need a ready-to-use subscription or self-hosted VPS server?",
    nodeIntro: "MerlinV2Ray is 100% free GPL-3.0 open-source software. Depending on whether you prefer a managed line or your own VPS, choose one of these two clean options:",
    jmsBadge: "MANAGED SUBSCRIPTION · AUTOMATIC IP REPLACEMENT",
    jmsTitle: "Just My Socks (IT7 / BandwagonHost)",
    jmsText: "CN2 GIA and Hong Kong CMI routing with automatic free IP replacement if blocked, plus native VLESS Reality Base64 subscriptions ready for atomic preflight sync in MerlinV2Ray.",
    jmsCta: "View Just My Socks Plans",
    v2Badge: "SISTER OPEN-SOURCE PROJECT · FOR VPS OWNERS",
    v2Title: "v2ray.now One-Prompt Server Toolkit",
    v2Text: "Already own a VPS? Use our sister open-source toolkit v2ray.now to deploy a TLS-camouflaged VLESS / VMess server and Cloudflare 10-second rescue flow, then import the URI straight into your router.",
    v2Cta: "Open v2ray.now Server Toolkit",
    researchEyebrow: "05 / SYSTEMS TECHNICAL REPORTS & ZENODO DOIS",
    researchTitle: "Four DOI-archived systems reports grounded in peer-reviewed literature.",
    researchIntro: "Every architectural invariant (7913/7914 split-horizon TCP DNS tunneling, Linux 2.6.36 to 5.4 split-toolchain ELF ABIs, write-ahead JFFS2 rollback, and five-gate QEMU verification) is published as a citable Zenodo technical note.",
    faqEyebrow: "06 / FREQUENTLY ASKED QUESTIONS",
    faqTitle: "Four things to check before installing.",
    faqs: [
      {
        q: "Does this run on stock ASUS firmware or unmodified upstream RMerl builds?",
        a: "MerlinV2Ray targets KoolCenter and KoolShare modified Asuswrt / Merlin firmware builds with Software Center (/koolshare and /usr/bin/skipd). The 67-entry directory maps 63 Asus models and 4 Netgear KoolCenter-ported models.",
      },
      {
        q: "Will installing or upgrading overwrite xray or chinadns-ng from other router plugins?",
        a: "No. Binaries live exclusively in /koolshare/merlinray/bin and process lifecycle checks /proc/<pid>/cmdline strictly for /koolshare/merlinray/ paths, leaving /koolshare/bin shared binaries and foreign processes untouched.",
      },
      {
        q: "How much free JFFS space is required on older routers?",
        a: "Compressed packages measure 6.11 to 7.23 MiB (6.11 MiB on arm Linux 2.6, 6.99 to 7.23 MiB on modern targets). Because upgrades stage a verified backup snapshot before mutating files, at least 15 MiB of free /jffs space is recommended.",
      },
      {
        q: "What happens if ChinaDNS-NG crashes post-start or I uninstall the plugin?",
        a: "Startup verifies live socket listening and 7914 config hash parity before modifying dnsmasq; if a daemon crashes later, the 2-minute watchdog strips no-resolv to restore ISP DNS if reload fails. Uninstalling symmetrically removes all MERLINRAY rules and hooks.",
      },
    ],
    footerNote: "MerlinV2Ray v1.0.2 is released under GPL-3.0; technical reports are archived on Zenodo under CC BY 4.0. Zero router-panel telemetry or remote ad requests.",
  },
} as const;
