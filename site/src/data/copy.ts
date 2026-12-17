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
    metaDesc: "面向梅林改版与官改软件中心路由器的零后台广告 V2Ray / Xray 透明代理插件。单包 5.5 至 7.3 MiB 免改脚本直传安装，私有目录隔离不伤共存插件，覆盖 7 大硬件平台 67 款机型目录，支持一句话交给桌面 AI 自动部署。",
    aiMetaTitle: "MerlinV2Ray v1.0.1 AI 自动部署工程书与 Agent Skill 规范 | 梅林路由器 SSH 交付",
    aiMetaDesc: "复制一句脱敏指令让 Claude Code、Cursor、Codex 或 WorkBuddy 复用本地 SSH 凭据自动识别路由器芯片架构与内核，完成 MerlinV2Ray v1.0.1 私有目录安装、双核心健康验收与版本回退。",
    navHome: "首页",
    navModels: "机型查包",
    navPackages: "离线包下载",
    navAi: "AI 工程书",
    navGithub: "GitHub",
    navLangLabel: "English",
    heroEyebrow: "MERLINV2RAY v1.0.1 · 纯净开源 GPL-3.0 · 7 大平台私有隔离架构",
    heroTitle: "华硕与梅林改版路由器的纯净 V2Ray 透明代理插件。",
    heroSub: "路由器插件面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离与双进程（Xray + ChinaDNS-NG TCP 隧道）原子验活，单包 5.5 至 7.3 MiB 免改软件中心脚本直接上传即可安装。",
    promptLabel: "推荐方式：复制这一句脱敏指令发给桌面 AI（Claude Code / Cursor / Codex / WorkBuddy）",
    promptText: "帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。",
    sshLabel: "或者你自己进路由器 SSH 执行单行自动识机型安装命令：",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "复制指令",
    copiedBtn: "已复制",
    stats: [
      { num: "0", label: "路由器插件后台外联与远程广告请求" },
      { num: "5.5~7.3 MiB", label: "单包精简体积（建议可用 JFFS ≥ 10 MiB）" },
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
    pkgNote: "离线包采用 merlinray 模块命名且安装脚本零篡改软件中心文件，新旧两代软件中心直接上传均不触发非法关键词拦截；每个已发版本号严格不可变并附 SHA-256 清单。",
    auditEyebrow: "03 / 为什么重新做一套干净版本",
    auditTitle: "家庭网关后台不该变成第三方远程广告牌。",
    auditIntro: "路由器握着全屋所有设备的流量入口。我们把核心程序彻底收进插件私有目录，用事务级自检守护原厂 DNS 与共存插件安全。",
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
        title: "双进程验活保护原厂 DNS",
        text: "Xray 内置本地 7914 加密 DNS 隧道对接 ChinaDNS-NG TCP 上游，双进程全部存活通过后才切换 dnsmasq，任何异常立即自动回退原厂直连 DNS。",
      },
      {
        title: "Linux 2.6 老内核至 Wi-Fi 7 分级适配",
        text: "arm 老机型采用 Go 1.23 编译 Xray v25.1.30 满足 Linux 2.6.32+ 内核下限，现代 4.x 与 5.4 内核平台采用 Xray v26.11.9，单包 5.5 至 7.3 MiB。",
      },
      {
        title: "事务级安装与不可变版本回退",
        text: "安装或升级过程中任一文件写入或服务重启未通过，自动回滚旧版文件与运行状态并返回错误码；已发布版本附件严格不可变。",
      },
      {
        title: "七包真二进制 QEMU 与故障注入门禁",
        text: "CI 直接解包全部 7 个成品压缩包，在 QEMU 下逐包实跑 ChinaDNS-NG 三模式参数与 Xray 三协议校验，并跑通 6 项故障注入回归。",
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
    faqEyebrow: "05 / 常见问题",
    faqTitle: "安装前必看的四个关键问题。",
    faqs: [
      {
        q: "原版华硕固件或原版英文 RMerl 固件可以直接装吗？",
        a: "本插件面向带有软件中心（存在 /koolshare 目录与 /usr/bin/skipd 服务）的梅林改版固件与官改固件。无软件中心环境的原厂固件需先刷入对应改版固件；目录收录 63 款华硕与 4 款网件改版机型硬件参数供对照。",
      },
      {
        q: "路由器上已经装了其他插件，安装或卸载会覆盖它们的 xray 吗？",
        a: "不会。v1.0.1 起所有二进制完全隔离在 /koolshare/merlinray/bin 私有目录，启停只操作本插件私有 PID，绝不触碰 /koolshare/bin 下的任何第三方共享文件。",
      },
      {
        q: "小闪存老机型安装前需要留多少 JFFS 可用空间？",
        a: "7 个平台压缩包体积在 5.5 至 7.3 MiB 之间（arm 老内核专版约 5.6 MiB，现代平台约 7.2 MiB）。安装器会自动预检空间，建议 /jffs 分区至少留出 10 MiB 以上可用余量。",
      },
      {
        q: "如果 DNS 子进程启动失败或卸载插件，会导致家里断网吗？",
        a: "不会。启动或升级时若 Xray 或 ChinaDNS-NG 任一未就绪，脚本在改写 dnsmasq 前就会自动中止并回滚原厂直连 DNS；卸载脚本会对称清空全部 MERLINRAY 规则链与钩子。",
      },
    ],
    footerNote: "MerlinV2Ray v1.0.1 遵循 GPL-3.0 开源协议发布；路由器插件管理面板零遥测、零远程广告请求。",
  },
  en: {
    htmlLang: "en",
    metaTitle: "MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers",
    metaDesc: "Zero-ad V2Ray / Xray transparent proxy plugin for Asuswrt-Merlin and KoolCenter routers. 5.5 to 7.3 MiB single package across 7 platforms with private /koolshare/merlinray/bin isolation, dual-daemon DNS health gates, and 1-line AI SSH delivery.",
    aiMetaTitle: "MerlinV2Ray v1.0.1 AI Engineering Book & Agent Skill | Safe Router SSH Delivery",
    aiMetaDesc: "Copy one credential-safe prompt for Claude Code, Cursor, or Codex to detect your router SoC, kernel, and JFFS free space over local SSH, deploy MerlinV2Ray v1.0.1, verify Xray + ChinaDNS-NG health, or roll back cleanly.",
    navHome: "Overview",
    navModels: "Router Lookup",
    navPackages: "Packages",
    navAi: "AI Book",
    navGithub: "GitHub",
    navLangLabel: "简体中文",
    heroEyebrow: "MERLINV2RAY v1.0.1 · CLEAN GPL-3.0 OPEN SOURCE · 7 ISOLATED ROUTER TARGETS",
    heroTitle: "Clean, ad-free V2Ray & Xray transparent proxy for Merlin routers.",
    heroSub: "Zero router-panel ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, atomic Xray + ChinaDNS-NG TCP DNS health gates, and 5.5 to 7.3 MiB packages across 67 router directory entries.",
    promptLabel: "Recommended: Copy one credential-safe prompt to your desktop AI (Claude Code / Cursor / Codex)",
    promptText: "Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.",
    sshLabel: "Or run the one-line auto-detecting installer directly inside router SSH:",
    sshCmd: "curl -4fsSL https://merlinv2ray.com/sh | sh",
    copyBtn: "Copy",
    copiedBtn: "Copied",
    stats: [
      { num: "0", label: "Router-panel external or ad requests" },
      { num: "5.5~7.3 MiB", label: "Package size (≥ 10 MiB free JFFS advised)" },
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
    pkgNote: "Named merlinray with zero Software Center script tampering, passing legacy and modern KoolCenter offline upload checks with immutable versioned releases and SHA-256 manifests.",
    auditEyebrow: "03 / WHY A CLEAN REBUILD",
    auditTitle: "Your home gateway UI should never execute remote ad HTML.",
    auditIntro: "Your router sits in front of every device on your LAN. We isolate binaries privately, validate DNS daemons atomically before switching dnsmasq, and preserve coexisting plugins.",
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
        title: "Atomic Dual-Daemon DNS Gate",
        text: "Xray exposes a loopback TCP DNS tunnel (127.0.0.1:7914) feeding ChinaDNS-NG (-t tcp://127.0.0.1#7914). dnsmasq switches only after both daemons pass liveness checks.",
      },
      {
        title: "Linux 2.6.36 to Wi-Fi 7 Kernel ABI Fit",
        text: "The arm package compiles Xray v25.1.30 with Go 1.23 for official Linux 2.6.32+ kernel compatibility, while Linux 4.x/5.4 targets ship Xray v26.11.9 (5.5 to 7.3 MiB).",
      },
      {
        title: "Transactional Install & Rollback",
        text: "Any copy failure or post-upgrade daemon startup failure triggers automatic rollback to the prior version and exits non-zero. Published release tags are strictly immutable.",
      },
      {
        title: "7-Tarball QEMU & Fault-Injection CI",
        text: "CI unpacks all 7 final tarballs, runs every packaged ChinaDNS-NG and Xray binary under QEMU user-mode across 3 modes and 3 protocols, plus 6 fault-injection regressions.",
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
    faqEyebrow: "05 / FREQUENTLY ASKED QUESTIONS",
    faqTitle: "Four things to check before installing.",
    faqs: [
      {
        q: "Does this run on stock ASUS firmware or unmodified upstream RMerl builds?",
        a: "MerlinV2Ray targets KoolCenter and KoolShare modified Asuswrt / Merlin firmware builds with Software Center (/koolshare and /usr/bin/skipd). The 67-entry directory maps 63 Asus models and 4 Netgear KoolCenter-ported models.",
      },
      {
        q: "Will installing or uninstalling overwrite xray or chinadns-ng from other router plugins?",
        a: "No. Starting in v1.0.1, binaries live exclusively in /koolshare/merlinray/bin and process lifecycle uses owned PID files, leaving /koolshare/bin shared binaries untouched.",
      },
      {
        q: "How much free JFFS space is required on older routers?",
        a: "Compressed packages measure 5.5 to 7.3 MiB (~5.6 MiB on arm Linux 2.6, ~7.2 MiB on modern 64-bit targets). The installer prechecks space automatically; at least 10 MiB of free space on /jffs is recommended.",
      },
      {
        q: "What happens if ChinaDNS-NG fails to start or I uninstall the plugin?",
        a: "If either Xray or ChinaDNS-NG fails startup validation, MerlinV2Ray aborts before modifying dnsmasq and preserves stock LAN DNS. Uninstalling symmetrically removes the MERLINRAY NAT chain, ipsets, and hooks.",
      },
    ],
    footerNote: "MerlinV2Ray v1.0.1 is released under the GPL-3.0 License; the router admin module makes zero telemetry and zero remote ad requests.",
  },
} as const;
