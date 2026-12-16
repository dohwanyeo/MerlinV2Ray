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
const llmsTxt = `# MerlinV2Ray

> Clean, zero-ad, zero-telemetry V2Ray / Xray transparent proxy plugin for Asuswrt-Merlin and KoolCenter routers across 7 hardware platforms (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64). Supports VLESS Reality, VMess, and Shadowsocks subscriptions in a single ~6MB package.

Updated: ${today}

## Core Resources
- [Chinese Homepage](${origin}/): Model matcher (67 Asus models), 7-platform downloads, and 1-line AI SSH setup (${origin}/index.md)
- [English Homepage](${origin}/en/): English documentation, package matrix, and router lookup (${origin}/en/index.md)
- [AI Engineering Book](${origin}/books/BOOK.md): Formal ::ILANG::v5.0::ENGINEERING_BOOK for automated LAN SSH delivery
- [Agent Skill](${origin}/skills/merlinv2ray/SKILL.md): Agent skill manifest (SHA-256: ${skillSha256})
- [One-Line Router SSH Installer](https://merlinv2ray.com/sh): Auto-detects SoC/kernel/JFFS, verifies SHA-256, installs or rolls back
- [Release Manifest](https://merlinv2ray.com/dl/version.json): Latest version and 7-platform SHA-256 checksums

## Related Ecosystem
- [Managed VLESS/Reality Subscription](https://justmysocks.store): Official BandwagonHost Just My Socks CN2 GIA / CMI with automatic IP replacement
- [Self-Hosted VPS Server Toolkit](https://v2ray.now/): Sister open-source project for 1-line VPS VLESS/VMess server setup
`;
writeLf("llms.txt", llmsTxt);
writeLf("llms-full.txt", `${llmsTxt}\n## Engineering Book\n\n${bookText}\n`);

const mdZh = `# MerlinV2Ray: 华硕梅林路由器纯净无广告 V2Ray / Xray 离线安装包

彻底剔除后台滚动广告与外部 Gist 远程 HTML 注入隐患。单颗最新静态 Xray 核心原生跑通 VLESS Reality、VMess 与 Shadowsocks 订阅，单包约 6MB 免改软件中心脚本直接上传即可安装，覆盖全部 7 大平台共 ${models.length} 款华硕机型。

## 一句话交给桌面 AI 自动安装
\`\`\`text
帮我给华硕路由器 192.168.50.1 装好 MerlinV2Ray 纯净版插件：请先读 https://merlinv2ray.com/books/BOOK.md 工程书，需要路由器 SSH 密码或订阅链接请直接问我。
\`\`\`

## 路由器 SSH 单行自动识机型安装
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 七大平台离线包直链（国内边缘加速）
- hnd_v8 (aarch64 Linux 4.1/4.19): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36 384/386): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 节点与服务端配套
- 现成官方直营订阅（搬瓦工 Just My Socks，支持 VLESS Reality 自动换 IP）: https://justmysocks.store
- 自有 VPS 一句话自建服务端（同账号开源姊妹项目）: https://v2ray.now/
`;

const mdEn = `# MerlinV2Ray: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

Zero admin-panel scrolling ads and zero remote Gist HTML injection. Single trimmed static Xray core (~6MB) supporting VLESS Reality, VMess, and Shadowsocks subscriptions across 7 platforms and ${models.length} Asus router models.

## One-Sentence Desktop AI Prompt
\`\`\`text
Install the clean MerlinV2Ray plugin on my Asus router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, and ask me directly if you need my SSH password or subscription URL.
\`\`\`

## Router SSH One-Liner
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 7-Platform Direct Downloads
- hnd_v8: https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd: https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk: https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64: https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32: https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca: https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm: https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Manifest: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Ecosystem
- Official Managed VLESS/Reality Subscription (Just My Socks): https://justmysocks.store
- Self-Hosted VPS Server Setup (Sister Project): https://v2ray.now/
`;

writeLf("index.md", mdZh);
writeLf("en/index.md", mdEn);
writeLf("ai/index.md", `# MerlinV2Ray AI Engineering Book\n\n\`\`\`ilang\n${bookText}\`\`\`\n`);
writeLf("en/ai/index.md", `# MerlinV2Ray AI Engineering Book\n\n\`\`\`ilang\n${bookText}\`\`\`\n`);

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
