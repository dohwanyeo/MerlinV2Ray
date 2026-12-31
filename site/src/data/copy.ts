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
    arch: "博通 64 位 (aarch64 · Xray v26.11.9)",
    archEn: "Broadcom 64-bit (aarch64 · Xray v26.11.9)",
    kernel: "Linux 4.1 / 4.19",
    examplesZh: modelsForPlatform("hnd_v8", 8),
    examplesEn: modelsForPlatform("hnd_v8", 8),
  },
  {
    id: "hnd",
    pkg: "merlinray_hnd.tar.gz",
    arch: "博通 32 位 (armv7l · Xray v26.11.9)",
    archEn: "Broadcom 32-bit (armv7l · Xray v26.11.9)",
    kernel: "Linux 4.1 / 4.19",
    examplesZh: modelsForPlatform("hnd", 8),
    examplesEn: modelsForPlatform("hnd", 8),
  },
  {
    id: "mtk",
    pkg: "merlinray_mtk.tar.gz",
    arch: "联发科 64 位 (aarch64 · Xray v26.11.9)",
    archEn: "MediaTek Filogic 64-bit (aarch64 · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("mtk", 6),
    examplesEn: modelsForPlatform("mtk", 6),
  },
  {
    id: "ipq64",
    pkg: "merlinray_ipq64.tar.gz",
    arch: "高通 Wi-Fi 7 64 位 (aarch64 · Xray v26.11.9)",
    archEn: "Qualcomm Wi-Fi 7 64-bit (aarch64 · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("ipq64", 6),
    examplesEn: modelsForPlatform("ipq64", 6),
  },
  {
    id: "ipq32",
    pkg: "merlinray_ipq32.tar.gz",
    arch: "高通 Wi-Fi 7 32 位 (armv7l · Xray v26.11.9)",
    archEn: "Qualcomm Wi-Fi 7 32-bit (armv7l · Xray v26.11.9)",
    kernel: "Linux 5.4",
    examplesZh: modelsForPlatform("ipq32", 6),
    examplesEn: modelsForPlatform("ipq32", 6),
  },
  {
    id: "qca",
    pkg: "merlinray_qca.tar.gz",
    arch: "高通 IPQ8074 32 位 (armv7l · Xray v26.11.9)",
    archEn: "Qualcomm IPQ8074 32-bit (armv7l · Xray v26.11.9)",
    kernel: "Linux 4.4",
    examplesZh: modelsForPlatform("qca", 6),
    examplesEn: modelsForPlatform("qca", 6),
  },
  {
    id: "arm",
    pkg: "merlinray_arm.tar.gz",
    arch: "经典 384/386 老机型专版 (armv7l · Xray v25.1.30)",
    archEn: "Legacy 384/386 Build (armv7l · Go 1.23 Xray v25.1.30)",
    kernel: "Linux 2.6.36",
    examplesZh: modelsForPlatform("arm", 6),
    examplesEn: modelsForPlatform("arm", 6),
  },
];

export const COPY = {
  zh: {
    htmlLang: "zh-CN",
    metaTitle: "MerlinV2Ray: 华硕梅林与官改科学上网插件 · 纯净无广告 Xray / V2Ray 离线安装包",
    metaDesc: "专为华硕官改与梅林改版固件打造的纯净无广告科学上网插件（Xray / V2Ray 透明代理）。单包 6.16 至 7.29 MiB 进软件中心直接离线安装，不伤其他插件、掉线自动防断网，支持 67 款机型与 VLESS Reality。",
    aiMetaTitle: "MerlinV2Ray v1.0.15 AI 自动部署指南与安装规范 | 梅林路由器一键代装",
    aiMetaDesc: "复制一句脱敏指令让 Claude Code、Cursor 或 Codex 复用本地 SSH 凭据自动识别路由器型号，完成 MerlinV2Ray v1.0.15 纯净安装、连通性检查与版本回退。",
    researchMetaTitle: "MerlinV2Ray 系统工程技术报告与 Zenodo DOI 文献归档 (TR-2026-01 至 04)",
    researchMetaDesc: "收录嵌入式 Linux 网关分域防污染 DNS 本地 TCP 隧道、67 款梅林路由器跨代内核 ELF ABI 矩阵、JFFS2 闪存事务回滚与五道 QEMU 门禁的 4 篇 Zenodo DOI 技术报告。",
    navHome: "首页",
    navModels: "按型号找包",
    navPackages: "离线包下载",
    navGuides: "机型教程",
    navResearch: "学术报告",
    navAi: "AI 代装",
    navGithub: "GitHub",
    navLangLabel: "English",
    heroEyebrow: "MERLINV2RAY v1.0.15 · 免费开源 GPL-3.0 · 华硕官改与梅林软件中心专用纯净版",
    heroTitle: "给华硕梅林与官改路由器装一个干净、无广告、不断网的科学上网插件。",
    heroSub: "受够了打开路由器后台全是滚动推广横幅、一升级就把别的插件搞崩、或者节点抽风害全家连国内网页都打不开？MerlinV2Ray 管理界面零广告外联、独立目录共存不冲突、节点异常自动切回宽带直连，单包 6.16 至 7.29 MiB 进软件中心直接上传就能用。",
    heroPrimaryBtn: "按路由器型号下载离线包",
    promptTag: "桌面 AI 一句话代装",
    promptMoreLabel: "自动代装说明",
    promptLabel: "不想自己查芯片型号？复制下面这句话发给电脑上的 Claude Code、Cursor、Codex 或 WorkBuddy 自动装好：",
    promptText: "帮我给局域网路由器 192.168.50.1 安装 MerlinV2Ray 纯净版：请先阅读 https://merlinv2ray.com/books/BOOK.md 安装规范并按步骤执行，复用我电脑现有 SSH 配置或打开本地终端让我自行输入密码，全程不要在聊天框索要或回显明文密码。",
    sshTag: "老玩家 SSH 一键安装",
    sshLabel: "习惯自己连路由器 SSH 的玩家，粘贴这一行命令自动识别机型并完成安装：",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "复制指令",
    copiedBtn: "已复制",
    stats: [
      { num: "0 广告", label: "路由器管理面板零推广横幅与外联" },
      { num: "67 款", label: "支持华硕与网件改版固件主流机型" },
      { num: "6.16~7.29 MiB", label: "轻量离线包（建议可用 JFFS ≥ 15 MiB）" },
      { num: "自动防断网", label: "节点异常 2 分钟内自动切回宽带直连" },
    ],
    selectorEyebrow: "01 / 按路由器型号找离线包",
    selectorTitle: "输入你的路由器型号，直接下载对应离线安装包。",
    selectorNote: "已整理好 63 款华硕与 4 款网件改版固件机型的对应关系。不用自己查 CPU 是几核几位，也不用纠结选 full 还是 lite，搜你的型号（如 AX86U、GT-AX6000、BE88U、TX-AX6000、AC68U）点下载，进路由器“软件中心 -> 离线安装”上传即可。",
    searchPlaceholder: "输入路由器型号，例如 AX86U、GT-AX6000、BE88U、TX-AX6000、AC68U...",
    colModel: "路由器型号",
    colFw: "适用固件环境",
    colHardware: "处理器与系统",
    colPkg: "对应离线安装包（国内直连加速）",
    dlBtn: "下载离线包",
    pkgEyebrow: "02 / 七大架构离线包总表",
    pkgTitle: "软件中心直接上传不拦截，国内直连免翻下载。",
    pkgNote: "很多旧版离线包上传时会弹出“检测到离线安装包名有非法关键词”报错。MerlinV2Ray 采用合规包名，无需进后台删改软件中心系统脚本，网页直接上传一次通过。",
    auditEyebrow: "03 / 为什么很多老玩家换成了这套纯净版",
    auditTitle: "家里的主路由，干净和不断网比花哨功能重要十倍。",
    auditIntro: "主路由挂着全屋手机、电脑、电视和智能家居。我们砍掉了所有远程推广脚本和多余捆绑，只把透明分流与防断网这一件事做扎实。",
    audits: [
      {
        title: "路由器后台干干净净零广告",
        text: "彻底移除旧式插件每次打开面板自动拉取外部推广横幅的代码，管理页秒开且外部请求为 0，不往你的路由器后台塞任何第三方内容。",
      },
      {
        title: "装卸绝不搞崩同机其他插件",
        text: "核心程序全部放在插件自己的独立目录里，不覆盖软件中心公共文件，开关与卸载只管自己的进程，同机装的其他工具稳稳当当。",
      },
      {
        title: "节点抽风也不会害全家断网",
        text: "启动时确认防污染 DNS 通道真正连通才接管网络；万一半夜节点挂掉，后台每 2 分钟自动巡检并切回宽带默认 DNS，家里刷国内网页丝毫不受影响。",
      },
      {
        title: "十年前老 AC68U 到新款 Wi-Fi 7 通吃",
        text: "专门为 RT-AC68U、RT-AC88U 等老机型单独编译了兼容老系统的专版核心，新款 AX86U、GT-AX6000 到 BE88U Wi-Fi 7 全系支持 VLESS Reality。",
      },
      {
        title: "升级失败自动还原不丢配置",
        text: "更新版本前自动给旧文件和节点列表做完整备份，哪怕中途意外断电或网络中断也能原样退回，不用担心升成半残废重刷固件。",
      },
      {
        title: "订阅更新先验活再热切换",
        text: "原生支持 VLESS Reality、VMess 与 Shadowsocks 订阅链接。每次定时更新订阅都会先在后台测试通过再切换，订阅接口抽风时自动保留原可用节点。",
      },
    ],
    nodeEyebrow: "04 / 节点订阅与自建服务端配套",
    nodeTitle: "手里还没有可用订阅，或者想用自己的 VPS 搭节点？",
    nodeIntro: "插件本身永久免费开源，不捆绑任何机场。根据你手里有没有海外服务器，只有下面这两条干净省心的路子：",
    jmsBadge: "搬瓦工官方直营订阅 · 适合没 VPS 图省心的用户",
    jmsTitle: "Just My Socks (IT7 / 搬瓦工直营)",
    jmsText: "走电信 CN2 GIA 与香港 CMI 精品线路，IP 万一被封系统后台免费自动换新 IP，主力套餐已支持 VLESS Reality。买完把后台订阅链接贴进 MerlinV2Ray 打开定时同步，换 IP 也会自动跟进无需手动改配置。",
    jmsCta: "查看 Just My Socks 官方套餐",
    v2Badge: "标准协议直连导入 · 适合已有海外 VPS 的玩家",
    v2Title: "自有 VPS 标准节点直连",
    v2Text: "如果你手里已经有海外 VPS 并搭好了 VLESS Reality、VMess AEAD 或 Shadowsocks 2022 服务端，直接把 vless://、vmess:// 或 ss:// 节点链接贴进路由器面板（或 SSH 传入 --uri），后台会先做完整 TLS 证书与配置预检再切换。",
    v2Cta: "查看 Reality 与 TLS 接入规范",
    faqEyebrow: "05 / 安装前常见问题",
    faqTitle: "装之前花半分钟看一眼这四个问题。",
    faqs: [
      {
        q: "华硕原厂固件或原版英文梅林固件可以直接上传安装吗？",
        a: "需要路由器后台带有“软件中心”（常见于酷友社梅林改版固件和华硕官改固件）。如果还是买来没动过的华硕原厂固件，需要先刷入对应机型的官改或梅林改版固件再安装。",
      },
      {
        q: "路由器上已经装了其他工具，再装这个会冲突吗？",
        a: "不会冲突。MerlinV2Ray 的程序完全放在独立专属目录，不会覆盖其他插件的文件，卸载时也只清理自己的规则和目录。不过同一时间建议只开启一个透明代理插件接管网络。",
      },
      {
        q: "老路由器安装前需要留多少 JFFS 可用空间？",
        a: "安装包本身只有 6.16 至 7.29 MiB。因为在线升级时系统会先备份一份旧文件防出错，建议路由器后台显示的 JFFS 可用空间留出 15 MiB 以上；如果空间不够，删掉一两个平时不用的老插件就够了。",
      },
      {
        q: "万一节点失效或者不想用了卸载，会不会导致家里上不了网？",
        a: "不会。运行期间如果节点进程意外挂掉，每 2 分钟一次的后台巡检会自动恢复宽带默认 DNS，保证家里正常上国内网；在软件中心点停用或卸载也会干干净净还原路由器原本的网络设置。",
      },
    ],
    footerBrandTitle: "MerlinV2Ray · 华硕官改与梅林路由器纯净透明代理插件",
    footerNote: "MerlinV2Ray v1.0.15 基于 GPL-3.0 协议免费开源，路由器后台零遥测、零远程广告请求。项目代码与系统架构报告已永久归档于 Zenodo（DOI: 10.5281/zenodo.25817912）。",
  },
  en: {
    htmlLang: "en",
    metaTitle: "MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin",
    metaDesc: "Zero-ad V2Ray & Xray transparent proxy for Asuswrt-Merlin and KoolCenter routers. Upload 6.16-7.29 MiB offline packages in Software Center across 67 models.",
    aiMetaTitle: "MerlinV2Ray v1.0.15 AI Router Setup Guide & LAN SSH Skill",
    aiMetaDesc: "Copy one credential-safe prompt so Claude Code, Cursor, or Codex detects your router model and installs, verifies, or rolls back MerlinV2Ray over LAN SSH.",
    researchMetaTitle: "MerlinV2Ray Systems Technical Reports & Zenodo DOI Archive",
    researchMetaDesc: "Citable technical reports on split-horizon TCP router DNS tunnels, 67-model Linux 2.6-5.4 ELF ABIs, JFFS2 flash rollback, and QEMU verification with DOIs.",
    navHome: "Overview",
    navModels: "Find My Router",
    navPackages: "Downloads",
    navGuides: "Router Guides",
    navResearch: "Research",
    navAi: "AI Setup",
    navGithub: "GitHub",
    navLangLabel: "简体中文",
    heroEyebrow: "MERLINV2RAY v1.0.15 · FREE GPL-3.0 OPEN SOURCE · FOR ASUSWRT-MERLIN & KOOLCENTER",
    heroTitle: "A clean, ad-free V2Ray & Xray plugin for Asus and Merlin routers.",
    heroSub: "Tired of router plugins injecting scrolling ad banners into your admin panel, breaking other installed tools on update, or dropping your whole home Wi-Fi offline when a proxy node hiccups? MerlinV2Ray runs with zero panel ads, isolated private directories, and automatic ISP DNS fallback in a compact 6.16 to 7.29 MiB package.",
    heroPrimaryBtn: "Find My Router Package",
    promptTag: "1-SENTENCE AI SETUP",
    promptMoreLabel: "AI Setup Guide",
    promptLabel: "Skip looking up CPU architectures. Send this single prompt to Claude Code, Cursor, or Codex on your computer:",
    promptText: "Install the clean MerlinV2Ray plugin on my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, reuse my local SSH config or open a local terminal prompt so I enter my password privately, and never ask for or echo plaintext passwords in chat.",
    sshTag: "ROUTER SSH ONE-LINER",
    sshLabel: "Prefer running SSH yourself? Paste one command on your router to auto-detect your model and install:",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "Copy",
    copiedBtn: "Copied",
    stats: [
      { num: "0 Ads", label: "Zero router-panel banners or external calls" },
      { num: "67 Models", label: "Asus and Netgear modified firmware directory" },
      { num: "6.16~7.29 MiB", label: "Compact tarballs (≥ 15 MiB free JFFS advised)" },
      { num: "Auto-Recovery", label: "Restores ISP DNS within 2 min on node crash" },
    ],
    selectorEyebrow: "01 / FIND YOUR ROUTER PACKAGE",
    selectorTitle: "Type your router model and download the matching offline tarball.",
    selectorNote: "Covers 63 Asus models and 4 Netgear KoolCenter-ported routers. No need to guess 32-bit vs 64-bit or full vs lite: filter by model name (e.g. AX86U, GT-AX6000, BE88U, TX-AX6000, AC68U) and upload the .tar.gz in Software Center -> Offline Install.",
    searchPlaceholder: "Search your router model, e.g. AX86U, GT-AX6000, BE88U, TX-AX6000, AC68U...",
    colModel: "Router Model",
    colFw: "Compatible Firmware",
    colHardware: "Processor & OS",
    colPkg: "Offline Package (Direct Download)",
    dlBtn: "Download .tar.gz",
    pkgEyebrow: "02 / ALL 7 HARDWARE PACKAGES",
    pkgTitle: "Uploads cleanly in Software Center without keyword blocks.",
    pkgNote: "Legacy packages often trigger an illegal-keyword block in Software Center unless you hack system scripts. MerlinV2Ray uses a clean compliant package name so WebUI offline uploads succeed right away.",
    auditEyebrow: "03 / WHY ROUTER OWNERS SWITCH TO MERLINV2RAY",
    auditTitle: "Your home main router needs stability and cleanliness, not bloat.",
    auditIntro: "Every phone, laptop, TV, and smart home device depends on your main router. We stripped out all remote ad scripts and fragile shared-folder hacks to keep home routing rock solid.",
    audits: [
      {
        title: "Zero Admin Panel Ads",
        text: "Removes legacy code that pulls remote ad banners into your router dashboard. Your admin UI opens instantly and makes zero external HTTP requests.",
      },
      {
        title: "Never Breaks Other Plugins",
        text: "Keeps its binaries inside its own private folder instead of overwriting shared Software Center files, and stops only its own processes on update or uninstall.",
      },
      {
        title: "Protects Family Wi-Fi from Outages",
        text: "Verifies the clean DNS tunnel is alive before switching traffic, and automatically falls back to normal ISP DNS within 2 minutes if a proxy daemon ever crashes.",
      },
      {
        title: "Runs on 10-Year-Old AC68U & New Wi-Fi 7",
        text: "Includes a dedicated legacy build for classic RT-AC68U and RT-AC88U routers alongside modern builds for AX86U, GT-AX6000, and BE88U Wi-Fi 7 flagships.",
      },
      {
        title: "Safe Updates with Auto-Restore",
        text: "Backs up your existing files and node list before every update so an interrupted install restores your working setup cleanly without losing configurations.",
      },
      {
        title: "Tests Subscriptions Before Switching",
        text: "Supports VLESS Reality, VMess, and Shadowsocks Base64 feeds, testing every fetched update in the background before swapping so bad feeds never drop your connection.",
      },
    ],
    nodeEyebrow: "04 / NEED A SUBSCRIPTION OR SELF-HOSTED SERVER?",
    nodeTitle: "Two clean ways to power your router: managed line or your own VPS.",
    nodeIntro: "MerlinV2Ray is 100% free open-source software and never locks you to a provider. Pick whichever fits you best:",
    jmsBadge: "OFFICIAL BANDWAGONHOST SERVICE · HASSLE-FREE",
    jmsTitle: "Just My Socks (IT7 / BandwagonHost)",
    jmsText: "Premium CN2 GIA and Hong Kong CMI routes with free automatic IP replacement if an IP is ever blocked, plus native VLESS Reality Base64 subscriptions that sync automatically in MerlinV2Ray.",
    jmsCta: "View Just My Socks Plans",
    v2Badge: "STANDARD URI DIRECT IMPORT · FOR VPS OWNERS",
    v2Title: "Self-Hosted VLESS Reality & VMess",
    v2Text: "Already run your own VPS? Paste any standard vless:// (XTLS-Reality), vmess:// (AEAD + TLS), or ss:// URI straight into the router panel or --uri over SSH with strict TLS certificate verification.",
    v2Cta: "Read Reality & TLS Onboarding Guide",
    faqEyebrow: "05 / FREQUENTLY ASKED QUESTIONS",
    faqTitle: "Four quick answers before you install.",
    faqs: [
      {
        q: "Can I install this on unmodified stock ASUS firmware?",
        a: "Your router needs Software Center (/koolshare), which comes pre-installed on KoolCenter and KoolShare modified Asuswrt / Merlin firmware builds. If you are on factory stock firmware, flash the matching modified firmware build for your model first.",
      },
      {
        q: "Will installing or removing MerlinV2Ray break my other router plugins?",
        a: "No. MerlinV2Ray stores its programs in a dedicated private folder and never overwrites shared Software Center binaries. Just keep only one transparent-proxy plugin active at a time.",
      },
      {
        q: "How much free JFFS storage space should my router have?",
        a: "Each package is only 6.16 to 7.29 MiB. Because updates keep a temporary safety backup while installing, having at least 15 MiB of free JFFS space is recommended.",
      },
      {
        q: "Will my home internet go down if my proxy node dies or I uninstall?",
        a: "No. If a proxy daemon crashes and cannot restart, the 2-minute background check automatically restores your router's normal ISP DNS. Stopping or uninstalling cleanly removes all routing rules.",
      },
    ],
    footerBrandTitle: "MerlinV2Ray · Clean V2Ray & Xray Plugin for Asuswrt-Merlin Routers",
    footerNote: "MerlinV2Ray v1.0.15 is free GPL-3.0 open-source software with zero router-panel ads or telemetry. Code and systems architecture reports are archived on Zenodo (DOI: 10.5281/zenodo.25817912).",
  },
} as const;
