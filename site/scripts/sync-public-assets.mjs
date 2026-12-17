import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";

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

function copyBytesVerified(srcFile, dstRelPath, expectedMd5) {
  const buf = fs.readFileSync(srcFile);
  const actualMd5 = crypto.createHash("md5").update(buf).digest("hex");
  if (expectedMd5 && actualMd5 !== expectedMd5) {
    throw new Error(`MD5 mismatch for ${srcFile}: expected ${expectedMd5}, got ${actualMd5}`);
  }
  const full = path.join(pubDir, dstRelPath);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, buf);
}

const models = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/models.json"), "utf-8"));
const reportsData = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/research_reports.json"), "utf-8"));
const refsData = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/academic_references.json"), "utf-8"));
const reports = reportsData.reports;
const refMap = new Map(refsData.references.map((r) => [r.id, r]));
const entMap = new Map(refsData.entities.map((e) => [e.qid, e]));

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
            "Install, configure, verify, or roll back the clean ad-free MerlinV2Ray v1.0.2 (Xray VLESS/Reality + VMess + ChinaDNS-NG 7914 tunnel) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH.",
          url: `${origin}/skills/merlinv2ray/SKILL.md`,
          digest: `sha256:${skillSha256}`,
        },
      ],
    },
    null,
    2
  ) + "\n"
);

writeLf(".nojekyll", "");

// 3. Copy all 4 MD5-verified academic technical report PDFs to both /research/<slug>/paper.pdf and /en/research/<slug>/paper.pdf
for (const rep of reports) {
  const srcPdf = path.join(siteDir, `assets/papers/${rep.slug}.pdf`);
  copyBytesVerified(srcPdf, `research/${rep.slug}/paper.pdf`, rep.pdfMd5);
  copyBytesVerified(srcPdf, `en/research/${rep.slug}/paper.pdf`, rep.pdfMd5);
}

// 4. robots.txt (Agent-Ready Level 5 Content-Signal + 12 named AI crawlers)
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

// 5. sitemap.xml with bidirectional hreflang & real lastmod
const pairs = [
  { zh: `${origin}/`, en: `${origin}/en/` },
  ...(!isPages ? [{ zh: `${origin}/research/`, en: `${origin}/en/research/` }] : []),
  ...reports.map((r) => ({
    zh: `${origin}/research/${r.slug}/`,
    en: `${origin}/en/research/${r.slug}/`,
  })),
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

// 6. Generate Markdown twins for all 4 Technical Reports & Research Index
function renderReportMd(rep, lang) {
  const isZh = lang === "zh";
  const prefix = isZh ? "" : "/en";
  const pageUrl = `${origin}${prefix}/research/${rep.slug}/`;
  const pdfUrl = `${pageUrl}paper.pdf`;
  const cited = rep.citedIds.map((id) => refMap.get(id)).filter(Boolean);
  const headers = isZh ? rep.tableHeadersZh : rep.tableHeadersEn;
  const rows = isZh ? rep.tableRowsZh : rep.tableRowsEn;

  const lines = [
    `# ${rep.reportNumber}: ${isZh ? rep.titleZh : rep.titleEn}`,
    "",
    `- **Author**: Yeo, Dohwan (MerlinV2Ray Project)`,
    `- **Published**: ${rep.datePublished} (Version ${rep.version})`,
    `- **Zenodo DOI**: [${rep.doi}](https://doi.org/${rep.doi}) (Concept DOI: ${rep.conceptDoi})`,
    `- **PDF (${rep.pdfBytes} bytes, MD5 ${rep.pdfMd5})**: ${pdfUrl}`,
    `- **License**: CC BY 4.0`,
    "",
    `## ${isZh ? "摘要" : "Abstract"}`,
    "",
    isZh ? rep.abstractZh : rep.abstractEn,
    "",
    `**Keywords**: ${rep.keywords.join(", ")}`,
    "",
  ];

  for (const sec of rep.sections) {
    lines.push(`## ${isZh ? sec.headingZh : sec.headingEn}`, "");
    for (const para of isZh ? sec.bodyZh : sec.bodyEn) {
      lines.push(para, "");
    }
  }

  lines.push(`## ${isZh ? rep.tableCaptionZh : rep.tableCaptionEn}`, "");
  lines.push(`| ${headers.join(" | ")} |`);
  lines.push(`| ${headers.map(() => "---").join(" | ")} |`);
  for (const r of rows) {
    lines.push(`| ${r.join(" | ")} |`);
  }
  lines.push("");

  lines.push(`## ${isZh ? "术语定义与 Wikidata 锚定" : "Defined Terms & Wikidata Grounding"}`, "");
  for (const dt of rep.definedTerms) {
    const ent = entMap.get(dt.wikidataQid);
    lines.push(
      `- **${dt.termCode} (${isZh ? dt.nameZh : dt.nameEn})** [${ent ? `${ent.qid}` : dt.wikidataQid}](${ent ? ent.sameAs : ""}): ${
        isZh ? dt.descriptionZh : dt.descriptionEn
      }`
    );
  }
  lines.push("");

  lines.push(`## ${isZh ? "已核验参考文献" : "Verified References"}`, "");
  cited.forEach((ref, idx) => {
    lines.push(`${idx + 1}. ${ref.authors.join(", ")} (${ref.year}). **${ref.title}**. *${ref.venue}*. https://doi.org/${ref.doi}`);
  });
  lines.push("");
  return lines.join("\n");
}

for (const rep of reports) {
  writeLf(`research/${rep.slug}/index.md`, renderReportMd(rep, "zh"));
  writeLf(`en/research/${rep.slug}/index.md`, renderReportMd(rep, "en"));
}

const researchIndexZh = [
  `# MerlinV2Ray 系统工程技术报告与 Zenodo DOI 文献归档 (v1.0.2)`,
  "",
  `作者：Yeo, Dohwan (MerlinV2Ray Project) · 许可协议：CC BY 4.0 · 外部核验参考文献：${refsData.references.length} 篇`,
  "",
  `## 技术报告目录`,
  ...reports.map(
    (r) =>
      `- **${r.reportNumber}**: [${r.titleZh}](${origin}/research/${r.slug}/) · DOI: [${r.doi}](https://doi.org/${r.doi}) · [index.md](${origin}/research/${r.slug}/index.md) · [paper.pdf](${origin}/research/${r.slug}/paper.pdf)`
  ),
  "",
  `## 关联站点与工程资源`,
  `- 在线 67 机型查包器与一键部署官网: https://merlinv2ray.com/`,
  `- AI 部署工程书 (::ILANG::v5.0::ENGINEERING_BOOK v1.0.2): ${origin}/books/BOOK.md`,
  `- 源码仓库与 CITATION.cff: https://github.com/dohwanyeo/MerlinV2Ray`,
  "",
].join("\n");

const researchIndexEn = [
  `# MerlinV2Ray Systems Technical Reports & Zenodo DOI Archive (v1.0.2)`,
  "",
  `Author: Yeo, Dohwan (MerlinV2Ray Project) · License: CC BY 4.0 · Verified External References: ${refsData.references.length} DOIs`,
  "",
  `## Technical Reports Catalog`,
  ...reports.map(
    (r) =>
      `- **${r.reportNumber}**: [${r.titleEn}](${origin}/en/research/${r.slug}/) · DOI: [${r.doi}](https://doi.org/${r.doi}) · [index.md](${origin}/en/research/${r.slug}/index.md) · [paper.pdf](${origin}/en/research/${r.slug}/paper.pdf)`
  ),
  "",
  `## Ecosystem & Engineering Resources`,
  `- 67-Model Router Package Matcher & Main Site: https://merlinv2ray.com/en/`,
  `- AI Engineering Book (::ILANG::v5.0::ENGINEERING_BOOK v1.0.2): ${origin}/books/BOOK.md`,
  `- Source Repository & CITATION.cff: https://github.com/dohwanyeo/MerlinV2Ray`,
  "",
].join("\n");

writeLf("research/index.md", researchIndexZh);
writeLf("en/research/index.md", researchIndexEn);

// 7. llms.txt & llms-full.txt & homepage/AI Markdown twins
const reportBulletsLlms = reports
  .map(
    (r) =>
      `- [${r.reportNumber}: ${r.titleEn}](${origin}/en/research/${r.slug}/): Zenodo DOI https://doi.org/${r.doi} | Markdown (${origin}/en/research/${r.slug}/index.md) | PDF (${origin}/en/research/${r.slug}/paper.pdf)`
  )
  .join("\n");

const llmsTxt = `# MerlinV2Ray (v1.0.2)

> Clean, zero-ad V2Ray / Xray transparent proxy architecture for Asuswrt-Merlin and KoolCenter routers across 7 hardware platforms (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64). Private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS tunnel reconciliation, 2-minute fail-open watchdog, Go 1.23 Linux 2.6.36 support on arm, and 6.11 to 7.23 MiB single-package tarballs (>= 15 MiB free /jffs advised).

Updated: ${today}

## Core Resources
- [Chinese Portal](${origin}/): ${isPages ? "Academic Systems Research & DOI Archive" : `Model matcher (${models.length} router entries: 63 Asus + 4 Netgear KoolCenter ports), 7-platform downloads, and 1-line AI SSH setup`} (${origin}/index.md)
- [English Portal](${origin}/en/): English documentation, package matrix, and technical reports (${origin}/en/index.md)
- [AI Engineering Book](${origin}/books/BOOK.md): Formal ::ILANG::v5.0::ENGINEERING_BOOK v1.0.2 for automated credential-safe LAN SSH delivery
- [Agent Skill](${origin}/skills/merlinv2ray/SKILL.md): Agent skill manifest v1.0.2 (SHA-256: ${skillSha256})
- [One-Line Router SSH Installer](https://merlinv2ray.com/sh): Auto-detects SoC/kernel/JFFS, verifies SHA-256, installs, checks dual-daemon & 7914 tunnel health (--doctor), or rolls back
- [Release Manifest](https://merlinv2ray.com/dl/version.json): Latest version and 7-platform SHA-256 checksums

## Systems Technical Reports (Zenodo DOIs, Author: Yeo, Dohwan)
${reportBulletsLlms}

## Related Ecosystem
- [Managed VLESS/Reality Subscription](https://justmysocks.store): BandwagonHost Just My Socks CN2 GIA / CMI with automatic IP replacement
- [Self-Hosted VPS Server Toolkit](https://v2ray.now/): Sister open-source project for 1-line VPS VLESS/VMess server setup
`;

const fullReportsMd = reports.map((r) => renderReportMd(r, "en")).join("\n---\n\n");
writeLf("llms.txt", llmsTxt);
writeLf("llms-full.txt", `${llmsTxt}\n## Engineering Book\n\n${bookText}\n\n## Technical Reports Full Text\n\n${fullReportsMd}`);

const productMdZh = `# MerlinV2Ray v1.0.2: 华硕梅林与改版固件纯净无广告 V2Ray / Xray 离线安装包

路由器插件管理面板零滚动广告、零外部 Gist 远程 HTML 注入。采用 /koolshare/merlinray/bin 私有目录隔离（不伤其他共存插件）、Xray 7914 隧道加 ChinaDNS-NG TCP 双进程端口与配置摘要对账，以及每 2 分钟巡检防断网保护，单包 6.11 至 7.23 MiB（建议可用 JFFS 不少于 15 MiB），收录 7 大平台共 ${models.length} 条机型目录（63 款华硕与 4 款网件改版固件）。

## 一句话脱敏指令交给桌面 AI 自动部署
\`\`\`text
帮我给局域网路由器 192.168.50.1 部署 MerlinV2Ray 纯净版：请先读取 https://merlinv2ray.com/books/BOOK.md 工程书并按契约执行，复用我本机现有 SSH 配置或打开本地交互终端让我自行输入凭据，全程不要在聊天框索要或回显明文密码。
\`\`\`

## 路由器 SSH 单行自动识机型安装
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 七大平台离线包直链（国内边缘加速）
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30, 6.11 MiB): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 系统工程技术报告 (Zenodo DOIs)
${reports.map((r) => `- ${r.reportNumber}: ${r.titleZh} (https://doi.org/${r.doi})`).join("\n")}

## 节点与服务端配套
- 现成直营订阅（搬瓦工 Just My Socks，支持 VLESS Reality 自动换 IP）: https://justmysocks.store
- 自有 VPS 一句话自建服务端（同账号开源姊妹项目）: https://v2ray.now/
`;

const productMdEn = `# MerlinV2Ray v1.0.2: Clean Ad-Free V2Ray & Xray Plugin for Asuswrt-Merlin / KoolCenter Routers

Zero router-panel scrolling ads and zero remote Gist HTML injection. Built with private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS tunnel reconciliation, a 2-minute fail-open watchdog, Go 1.23 Linux 2.6.36 kernel ABI support on arm, and 6.11 to 7.23 MiB packages (>= 15 MiB free /jffs recommended) across 7 platforms and ${models.length} router directory entries (63 Asus + 4 Netgear KoolCenter ports).

## One-Sentence Credential-Safe Desktop AI Prompt
\`\`\`text
Deploy the clean MerlinV2Ray plugin to my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, use my local SSH config or open an interactive terminal prompt so I enter credentials locally, and never ask for or echo plaintext passwords in chat.
\`\`\`

## Router SSH One-Liner
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 7-Platform Direct Downloads
- hnd_v8 (aarch64 Linux 4.1/4.19, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd_v8.tar.gz
- hnd (armv7l Linux 4.1/4.19, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_hnd.tar.gz
- mtk (aarch64 Linux 5.4, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_mtk.tar.gz
- ipq64 (aarch64 Linux 5.4 Wi-Fi 7, Xray v26.11.9, 6.99 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq64.tar.gz
- ipq32 (armv7l Linux 5.4 Wi-Fi 7, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_ipq32.tar.gz
- qca (armv7l Linux 4.4, Xray v26.11.9, 7.23 MiB): https://merlinv2ray.com/dl/latest/merlinray_qca.tar.gz
- arm (armv7l Linux 2.6.36, Go 1.23 Xray v25.1.30, 6.11 MiB): https://merlinv2ray.com/dl/latest/merlinray_arm.tar.gz
- SHA-256 Manifest: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Systems Technical Reports (Zenodo DOIs)
${reports.map((r) => `- ${r.reportNumber}: ${r.titleEn} (https://doi.org/${r.doi})`).join("\n")}

## Ecosystem
- Managed VLESS/Reality Subscription (Just My Socks): https://justmysocks.store
- Self-Hosted VPS Server Setup (Sister Project): https://v2ray.now/
`;

const mdAiEn = `# MerlinV2Ray v1.0.2 AI Engineering Book (English Agent Guide + 7-Platform Reference + Canonical Spec)

This endpoint provides the English execution guide and 7-platform hardware matrix alongside the canonical \`::ILANG::v5.0::ENGINEERING_BOOK\` (\`LANG:zh\`) for deterministic router SSH delivery:

1. **Credential Safety**: Authenticate using the user's local \`~/.ssh/config\` or an interactive local terminal prompt. Never ask the user to paste plaintext SSH passwords into chat, and redact subscription URLs in output.
2. **Private Coexistence & Transactional Rollback**: MerlinV2Ray v1.0.2 installs binaries strictly under \`/koolshare/merlinray/bin/{xray,chinadns-ng}\`, verifies pre-upgrade SHA-256 backup manifests before modifying \`/koolshare\`, and manages daemons via owned PID files plus \`/proc/<pid>/cmdline\` checks without touching \`/koolshare/bin\`.
3. **Health Verification**: Always run \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor\` after install, sync, or rollback and confirm \`HEALTHY=1\` (verifying \`XRAY_PID\`, \`CDNS_PID\`, \`DISK_CFG_HAS_7914=1\`, \`LOADED_CFG_MATCH=1\`, and \`PORTS_LISTENING=1\` when enabled).

## 7-Platform Hardware & Kernel Reference Matrix (6.11 to 7.23 MiB, >= 15 MiB Free /jffs Recommended)

| Platform | Archive | ELF ABI | Kernel Target | Xray / Go Build | Size |
| :--- | :--- | :--- | :--- | :--- | :--- |
| \`hnd_v8\` | \`merlinray_hnd_v8.tar.gz\` | \`aarch64\` (64-bit) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | 6.99 MiB |
| \`hnd\` | \`merlinray_hnd.tar.gz\` | \`armv7l\` (32-bit) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | 7.23 MiB |
| \`mtk\` | \`merlinray_mtk.tar.gz\` | \`aarch64\` (64-bit) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | 6.99 MiB |
| \`ipq64\` | \`merlinray_ipq64.tar.gz\` | \`aarch64\` (64-bit) | Linux 5.4 (Wi-Fi 7) | Xray v26.11.9 / Go 1.27 | 6.99 MiB |
| \`ipq32\` | \`merlinray_ipq32.tar.gz\` | \`armv7l\` (32-bit) | Linux 5.4 (Wi-Fi 7) | Xray v26.11.9 / Go 1.27 | 7.23 MiB |
| \`qca\` | \`merlinray_qca.tar.gz\` | \`armv7l\` (32-bit) | Linux 4.4 | Xray v26.11.9 / Go 1.27 | 7.23 MiB |
| \`arm\` | \`merlinray_arm.tar.gz\` | \`armv7l\` (32-bit) | Linux 2.6.36 | Xray v25.1.30 / Go 1.23 | 6.11 MiB |

\`\`\`ilang
${bookText}\`\`\`
`;

writeLf("index.md", isPages ? researchIndexZh : productMdZh);
writeLf("en/index.md", isPages ? researchIndexEn : productMdEn);
writeLf("ai/index.md", `# MerlinV2Ray v1.0.2 AI 工程书\n\n\`\`\`ilang\n${bookText}\`\`\`\n`);
writeLf("en/ai/index.md", mdAiEn);

// 8. favicon.svg & pre-rendered 1200x630 og.png
writeLf(
  "favicon.svg",
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#181d27"/><path d="M16 47V17h7l9 16 9-16h7v30h-7V29l-9 15-9-15v18z" fill="#f8fafc"/></svg>\n`
);

const ogSrc = path.join(siteDir, "assets/og.png");
const ogDst = path.join(pubDir, "og.png");
fs.copyFileSync(ogSrc, ogDst);
const ogSize = fs.statSync(ogDst).size;
console.log(
  `Synced public assets for target=${isPages ? "pages" : "main"} (reports=${reports.length}, SKILL sha256=${skillSha256.slice(0, 16)}..., og.png=${ogSize}B)`
);
