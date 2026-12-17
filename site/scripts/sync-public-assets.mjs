import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";

const siteDir = process.cwd();
const repoRoot = path.resolve(siteDir, "..");
const pubDir = path.join(siteDir, "public");
const isPages = process.env.PUBLIC_SITE_TARGET === "pages";
const origin = isPages ? "https://dohwanyeo.github.io/MerlinV2Ray" : "https://merlinv2ray.com";
const today = "2026-12-16";

function writeLf(relPath, content) {
  const full = path.join(pubDir, relPath);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, content.replace(/\r\n/g, "\n"), "utf-8");
}

// 1. Copy sh/install.sh -> public/sh and public/install.sh
const shText = fs.readFileSync(path.join(repoRoot, "sh/install.sh"), "utf-8").replace(/\r\n/g, "\n");
writeLf("sh", shText);
writeLf("install.sh", shText);

// 2. Copy books/BOOK.md and skills/merlinv2ray/SKILL.md + compute SHA-256 for .well-known/agent-skills/index.json
const bookText = fs.readFileSync(path.join(repoRoot, "books/BOOK.md"), "utf-8").replace(/\r\n/g, "\n");
writeLf("books/BOOK.md", bookText);

const skillBytes = Buffer.from(
  fs.readFileSync(path.join(repoRoot, "skills/merlinv2ray/SKILL.md"), "utf-8").replace(/\r\n/g, "\n"),
  "utf-8"
);
fs.mkdirSync(path.join(pubDir, "skills/merlinv2ray"), { recursive: true });
fs.writeFileSync(path.join(pubDir, "skills/merlinv2ray/SKILL.md"), skillBytes);
const skillSha256 = crypto.createHash("sha256").update(skillBytes).digest("hex");

writeLf(
  ".well-known/agent-skills/index.json",
  JSON.stringify(
    {
      $schema: "https://agentskills.io/schemas/index.v0.2.0.json",
      skills: [
        {
          name: "merlinv2ray",
          type: "skill-md",
          description:
            "Install, configure, verify, or roll back the clean ad-free MerlinV2Ray (Xray VLESS/Reality + VMess) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH.",
          url: `${origin}/skills/merlinv2ray/SKILL.md`,
          digest: `sha256:${skillSha256}`,
        },
      ],
    },
    null,
    2
  ) + "\n"
);

// Also prevent GitHub Pages Jekyll from ignoring .well-known
writeLf(".nojekyll", "");

// 3. robots.txt (Agent-Ready Level 5 Content-Signal + 12 named AI crawlers)
const aiBots = [
  "GPTBot",
  "OAI-SearchBot",
  "ChatGPT-User",
  "ClaudeBot",
  "Claude-SearchBot",
  "PerplexityBot",
  "Google-Extended",
  "CCBot",
  "Bytespider",
  "Applebot-Extended",
  "meta-externalagent",
  "Amazonbot",
];
let robots = `Content-Signal: search=yes, ai-input=yes, ai-train=yes\n\nUser-agent: *\nAllow: /\n\n`;
for (const bot of aiBots) {
  robots += `User-agent: ${bot}\nAllow: /\n\n`;
}
robots += `Sitemap: ${origin}/sitemap.xml\n`;
writeLf("robots.txt", robots);

// 4. sitemap.xml with bidirectional hreflang & real lastmod
const pairs = [
  { zh: `${origin}/`, en: `${origin}/en/` },
  { zh: `${origin}/ai/`, en: `${origin}/en/ai/` },
];
let sitemap = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n`;
for (const p of pairs) {
  for (const cur of [p.zh, p.en]) {
    sitemap += `  <url>\n    <loc>${cur}</loc>\n    <lastmod>${today}</lastmod>\n`;
    sitemap += `    <xhtml:link rel="alternate" hreflang="zh-CN" href="${p.zh}" />\n`;
    sitemap += `    <xhtml:link rel="alternate" hreflang="en" href="${p.en}" />\n`;
    sitemap += `    <xhtml:link rel="alternate" hreflang="x-default" href="${p.zh}" />\n  </url>\n`;
  }
}
sitemap += `</urlset>\n`;
writeLf("sitemap.xml", sitemap);

// 5. llms.txt & llms-full.txt & Markdown twins (index.md)
const models = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/models.json"), "utf-8"));
const llmsTxt = `# MerlinV2Ray (v1.0.1)

> Clean, zero-ad V2Ray / Xray transparent proxy plugin for Asuswrt-Merlin and KoolCenter routers across 7 hardware platforms (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64). Private /koolshare/merlinray/bin binary isolation, atomic Xray + ChinaDNS-NG TCP DNS health gates, Go 1.23 Linux 2.6.36 support on arm, and 5.5 to 7.3 MiB single-package tarballs.

Updated: ${today}

## Core Resources
- [Chinese Homepage](${origin}/): Model matcher (${models.length} router entries: 63 Asus + 4 Netgear KoolCenter ports), 7-platform downloads, and 1-line AI SSH setup (${origin}/index.md)
- [English Homepage](${origin}/en/): English documentation, package matrix, and router lookup (${origin}/en/index.md)
- [AI Engineering Book](${origin}/books/BOOK.md): Formal ::ILANG::v5.0::ENGINEERING_BOOK v1.0.1 for automated credential-safe LAN SSH delivery
- [Agent Skill](${origin}/skills/merlinv2ray/SKILL.md): Agent skill manifest v1.0.1 (SHA-256: ${skillSha256})
- [One-Line Router SSH Installer](https://merlinv2ray.com/sh): Auto-detects SoC/kernel/JFFS, verifies SHA-256, installs, checks dual-daemon health (--doctor), or rolls back
- [Release Manifest](https://merlinv2ray.com/dl/version.json): Latest immutable version and 7-platform SHA-256 checksums

## Related Ecosystem
- [Managed VLESS/Reality Subscription](https://justmysocks.store): BandwagonHost Just My Socks CN2 GIA / CMI with automatic IP replacement
- [Self-Hosted VPS Server Toolkit](https://v2ray.now/): Sister open-source project for 1-line VPS VLESS/VMess server setup
`;
writeLf("llms.txt", llmsTxt);
writeLf("llms-full.txt", `${llmsTxt}\n## Engineering Book\n\n${bookText}\n`);

const mdZh = `# MerlinV2Ray v1.0.1: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包

路由器插件管理面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离（不伤其他共存插件）与 Xray + ChinaDNS-NG TCP 隧道双进程原子验活，单包 5.5 至 7.3 MiB（建议可用 JFFS 不少于 10 MiB），收录 7 大平台共 ${models.length} 条机型目录（63 款华硕与 4 款网件改版固件）。

## 一句话脱敏指令交给桌面 AI 自动部署
\`\`\`text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
\`\`\`

## 路由器 SSH 单行自动识机型安装
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 七大平台离线包直链（国内边缘加速）
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 节点与服务端配套
- 现成直营订阅（搬瓦工 Just My Socks，支持 VLESS Reality 自动换 IP）: https://justmysocks.store
- 自有 VPS 一句话自建服务端（同账号开源姊妹项目）: https://v2ray.now/
`;

const mdEn = `# MerlinV2Ray v1.0.1: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

Zero router-panel scrolling ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, atomic Xray + ChinaDNS-NG TCP DNS liveness gates, Go 1.23 Linux 2.6.36 kernel ABI support on arm, and 5.5 to 7.3 MiB packages across 7 platforms and ${models.length} router directory entries (63 Asus + 4 Netgear KoolCenter ports).

## One-Sentence Credential-Safe Desktop AI Prompt
\`\`\`text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
\`\`\`

## Router SSH One-Liner
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 7-Platform Direct Downloads
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Manifest: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Ecosystem
- Managed VLESS/Reality Subscription (Just My Socks): https://justmysocks.store
- Self-Hosted VPS Server Setup (Sister Project): https://v2ray.now/
`;

const mdAiEn = `# MerlinV2Ray v1.0.1 AI Engineering Book (English Agent Guide + Canonical Spec)

This endpoint provides the English execution guide alongside the canonical \`::ILANG::v5.0::ENGINEERING_BOOK\` (\`LANG:zh\`) for deterministic router SSH delivery:

1. **Credential Safety**: Authenticate using the user's local \`~/.ssh/config\` or an interactive local terminal prompt. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription URLs in output.
2. **Private Coexistence**: MerlinV2Ray v1.0.1 installs binaries strictly under \`/koolshare/merlinray/bin/{xray,chinadns-ng}\` and manages daemons via owned PID files, never overwriting \`/koolshare/bin\` or killing third-party plugins.
3. **Health Verification**: Always run \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor\` after install, sync, or rollback and confirm \`HEALTHY=1\` (verifying both \`XRAY_PID\` and \`CDNS_PID\` when enabled).

\`\`\`ilang
${bookText}\`\`\`
`;

writeLf("index.md", mdZh);
writeLf("en/index.md", mdEn);
writeLf("ai/index.md", `# MerlinV2Ray v1.0.1 AI 工程书\n\n\`\`\`ilang\n${bookText}\`\`\`\n`);
writeLf("en/ai/index.md", mdAiEn);

// 6. favicon.svg & deterministic 1200x630 og.png
writeLf(
  "favicon.svg",
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#181d27"/><path d="M16 47V17h7l9 16 9-16h7v30h-7V29l-9 15-9-15v18z" fill="#f8fafc"/></svg>\n`
);

// Generate crisp 1200x630 PNG social preview card
const W = 1200, H = 630;
const raw = Buffer.alloc((W * 3 + 1) * H);
for (let y = 0; y < H; y++) {
  const rowOff = y * (W * 3 + 1);
  raw[rowOff] = 0;
  for (let x = 0; x < W; x++) {
    const p = rowOff + 1 + x * 3;
    // Swiss light architectural card (#f7f8fa) with dark framing border & accent bar
    let r = 247, g = 248, b = 250;
    if (x < 24 || x >= W - 24 || y < 24 || y >= H - 24) {
      r = 24; g = 29; b = 39;
    } else if (y >= 84 && y <= 92 && x >= 80 && x <= 1120) {
      r = 37; g = 99; b = 235;
    } else if (x >= 80 && x <= 230 && y >= 150 && y <= 300) {
      // Bold geometric M emblem block
      r = 24; g = 29; b = 39;
      const lx = x - 80, ly = y - 150;
      const inM =
        (lx >= 28 && lx <= 46 && ly >= 30 && ly <= 120) ||
        (lx >= 104 && lx <= 122 && ly >= 30 && ly <= 120) ||
        (ly >= 30 && ly <= 95 && Math.abs((lx - 37) - (ly - 30) * 0.58) < 9 && lx <= 75) ||
        (ly >= 30 && ly <= 95 && Math.abs((113 - lx) - (ly - 30) * 0.58) < 9 && lx >= 75);
      if (inM) { r = 248; g = 250; b = 252; }
    } else if (y >= 510 && y <= 548 && x >= 80 && x <= 1120 && ((Math.floor(x / 160)) % 2 === 0)) {
      r = 232; g = 236; b = 244;
    }
    raw[p] = r; raw[p + 1] = g; raw[p + 2] = b;
  }
}
function pngChunk(type, buf) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(buf.length, 0);
  const t = Buffer.from(type, "ascii");
  const crcBuf = Buffer.concat([t, buf]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(zlib.crc32(crcBuf) >>> 0, 0);
  return Buffer.concat([len, t, buf, crc]);
}
const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(W, 0);
ihdr.writeUInt32BE(H, 4);
ihdr[8] = 8; ihdr[9] = 2; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
const ogPng = Buffer.concat([
  Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
  pngChunk("IHDR", ihdr),
  pngChunk("IDAT", zlib.deflateSync(raw, { level: 6 })),
  pngChunk("IEND", Buffer.alloc(0)),
]);
fs.writeFileSync(path.join(pubDir, "og.png"), ogPng);
console.log(`Synced public assets for target=${isPages ? "pages" : "main"} (SKILL sha256=${skillSha256.slice(0, 16)}..., og.png=${ogPng.length}B)`);
