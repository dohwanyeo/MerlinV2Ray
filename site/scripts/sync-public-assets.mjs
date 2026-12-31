import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";

const siteDir = process.cwd();
const repoRoot = path.resolve(siteDir, "..");
const pubDir = path.join(siteDir, "public");
const isPages = process.env.PUBLIC_SITE_TARGET === "pages";
const origin = isPages ? "https://dohwanyeo.github.io/MerlinV2Ray" : "https://merlinv2ray.com";
const today = "2026-12-31";

function writeLf(relPath, content) {
  const full = path.join(pubDir, relPath);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, content.replace(/\r\n/g, "\n"), "utf-8");
}

function removeIfExists(relPath) {
  const full = path.join(pubDir, relPath);
  if (fs.existsSync(full)) {
    fs.rmSync(full, { recursive: true, force: true });
  }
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
const releaseManifest = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/release_manifest.json"), "utf-8"));
const reportsData = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/research_reports.json"), "utf-8"));
const refsData = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/academic_references.json"), "utf-8"));
const fieldGuides = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/field_guides.json"), "utf-8"));
const routerGuidesData = JSON.parse(fs.readFileSync(path.join(repoRoot, "data/router_guides.json"), "utf-8"));
const routerGuides = routerGuidesData.guides;

const pkgs = releaseManifest.packages;
const mibValues = Object.values(pkgs).map((p) => Number(p.mib));
const minMib = Math.min(...mibValues).toFixed(2);
const maxMib = Math.max(...mibValues).toFixed(2);
const reports = reportsData.reports;
const refMap = new Map(refsData.references.map((r) => [r.id, r]));
const entMap = new Map(refsData.entities.map((e) => [e.qid, e]));

const PLATFORM_META = [
  { id: "hnd_v8", abi: "aarch64", kernel: "Linux 4.1/4.19", go: "Go 1.27" },
  { id: "hnd", abi: "armv7l", kernel: "Linux 4.1/4.19", go: "Go 1.27" },
  { id: "mtk", abi: "aarch64", kernel: "Linux 5.4", go: "Go 1.27" },
  { id: "ipq64", abi: "aarch64", kernel: "Linux 5.4 Wi-Fi 7", go: "Go 1.27" },
  { id: "ipq32", abi: "armv7l", kernel: "Linux 5.4 Wi-Fi 7", go: "Go 1.27" },
  { id: "qca", abi: "armv7l", kernel: "Linux 4.4", go: "Go 1.27" },
  { id: "arm", abi: "armv7l", kernel: "Linux 2.6.36", go: "Go 1.23" },
];

// 1. Copy sh/install.sh -> public/sh and public/install.sh + static dl/version.json
const shText = fs.readFileSync(path.join(repoRoot, "sh/install.sh"), "utf-8").replace(/\r\n/g, "\n");
writeLf("sh", shText);
writeLf("install.sh", shText);

const manifestJson = JSON.stringify(releaseManifest, null, 2) + "\n";
writeLf("dl/version.json", manifestJson);
writeLf("dl/latest/version.json", manifestJson);
const shaLines =
  Object.values(pkgs)
    .map((p) => `${p.sha256}  ${p.filename}`)
    .join("\n") + "\n";
writeLf("dl/latest/sha256sum.txt", shaLines);

const pubKeyPath = path.join(repoRoot, "plugin/merlinray/res/release-pubkey.pem");
const verSigPath = path.join(repoRoot, "data/version.json.sig");
const shaSigPath = path.join(repoRoot, "data/sha256sum.txt.sig");
if (fs.existsSync(pubKeyPath) && fs.existsSync(verSigPath) && fs.existsSync(shaSigPath)) {
  const pubKeyPem = fs.readFileSync(pubKeyPath, "utf-8");
  const verSigB64 = fs.readFileSync(verSigPath, "utf-8").trim();
  const shaSigB64 = fs.readFileSync(shaSigPath, "utf-8").trim();
  const vOk = crypto.verify("RSA-SHA256", Buffer.from(manifestJson, "utf-8"), pubKeyPem, Buffer.from(verSigB64, "base64"));
  const sOk = crypto.verify("RSA-SHA256", Buffer.from(shaLines, "utf-8"), pubKeyPem, Buffer.from(shaSigB64, "base64"));
  if (!vOk || !sOk) {
    throw new Error(`RSA-2048 signature verification failed (version.json=${vOk}, sha256sum.txt=${sOk})`);
  }
  writeLf("dl/version.json.sig", verSigB64 + "\n");
  writeLf("dl/latest/version.json.sig", verSigB64 + "\n");
  writeLf("dl/latest/sha256sum.txt.sig", shaSigB64 + "\n");
}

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
      $schema: "https://schemas.agentskills.io/discovery/0.2.0/schema.json",
      skills: [
        {
          name: "merlinv2ray",
          type: "skill-md",
          description:
            "Install, configure, verify, or roll back the clean ad-free MerlinV2Ray v1.0.15 (Xray VLESS/Reality + VMess + ChinaDNS-NG 7914 tunnel) transparent proxy plugin on Asuswrt-Merlin and KoolCenter routers over LAN SSH.",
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

// 3. Agent-Ready 100 discovery artifacts exclusively on merlinv2ray.com (never publish cards on static Pages where endpoints do not run)
const mainOnlyPaths = [
  "openapi.json",
  "9c7e3a51d4b84f20a6e18305b9c4d7e2.txt",
  "ai/index.ilang",
  ".well-known/api-catalog",
  ".well-known/mcp",
  ".well-known/ai-catalog.json",
  ".well-known/poppy.json",
  ".well-known/http-message-signatures-directory",
];

if (isPages) {
  for (const rel of mainOnlyPaths) removeIfExists(rel);
} else {
  const RO_ANNOTATIONS = {
    readOnlyHint: true,
    destructiveHint: false,
    idempotentHint: true,
    openWorldHint: false,
  };

  const mcpTools = [
    {
      name: "merlinv2ray_match_router",
      title: "Match Router Hardware Package",
      description:
        "Match an Asuswrt-Merlin or KoolCenter router model (e.g. RT-AX86U, GT-AX6000, RT-AC86U, RT-AC68U, TUF-BE6500) to its verified offline package, kernel ABI, exact byte size, and SHA-256 digest.",
      inputSchema: {
        type: "object",
        properties: {
          q: {
            type: "string",
            description: "Router model, SoC, or platform identifier, e.g. RT-AX86U, AC68U, BCM4912, hnd_v8",
          },
        },
        required: ["q"],
      },
      annotations: RO_ANNOTATIONS,
    },
    {
      name: "merlinv2ray_package_manifest",
      title: "Get v1.0.15 Offline Package Manifest",
      description:
        "Retrieve exact v1.0.15 release archive bytes, MiB sizes, Xray-core versions, SHA-256/MD5 checksums, and edge download URLs for one or all 7 hardware platforms.",
      inputSchema: {
        type: "object",
        properties: {
          platform: {
            type: "string",
            description: "Optional platform id: arm, hnd, hnd_v8, qca, mtk, ipq32, or ipq64",
          },
        },
      },
      annotations: RO_ANNOTATIONS,
    },
    {
      name: "merlinv2ray_search_docs",
      title: "Search Router Runbooks & Technical Reports",
      description:
        "Search MerlinV2Ray router compatibility entries, LAN SSH troubleshooting runbooks, and Zenodo DOI technical report summaries.",
      inputSchema: {
        type: "object",
        properties: {
          q: {
            type: "string",
            description: "Keyword or troubleshooting symptom, e.g. 7914, JFFS, Reality, rollback, AC86U",
          },
        },
        required: ["q"],
      },
      annotations: RO_ANNOTATIONS,
    },
  ];

  writeLf(
    ".well-known/mcp/server-card.json",
    JSON.stringify(
      {
        $schema: "https://static.modelcontextprotocol.io/schemas/v1/server-card.schema.json",
        name: "com.merlinv2ray/router-lookup",
        version: releaseManifest.version,
        protocolVersion: "2025-06-18",
        description:
          "Read-only MCP lookup for 67 Asuswrt-Merlin router models, v1.0.15 SHA-256 tarballs, and SSH guides.",
        documentationUrl: "https://merlinv2ray.com/ai/",
        remotes: [
          {
            type: "streamable-http",
            url: "https://merlinv2ray.com/mcp",
          },
        ],
        serverInfo: {
          name: "merlinv2ray-lookup",
          version: releaseManifest.version,
          title: "MerlinV2Ray Router & Package Lookup",
        },
        transport: {
          type: "streamable-http",
          endpoint: "https://merlinv2ray.com/mcp",
        },
        capabilities: {
          tools: {
            listChanged: false,
          },
        },
        tools: mcpTools,
      },
      null,
      2
    ) + "\n"
  );

  writeLf("9c7e3a51d4b84f20a6e18305b9c4d7e2.txt", "9c7e3a51d4b84f20a6e18305b9c4d7e2\n");

  writeLf(
    ".well-known/api-catalog",
    JSON.stringify(
      {
        linkset: [
          {
            anchor: "https://merlinv2ray.com/api/",
            "service-desc": [
              {
                href: "https://merlinv2ray.com/openapi.json",
                type: "application/json",
              },
            ],
            "service-doc": [
              {
                href: "https://merlinv2ray.com/llms.txt",
                type: "text/plain",
              },
            ],
            status: [
              {
                href: "https://merlinv2ray.com/api/health",
                type: "application/json",
              },
            ],
          },
        ],
      },
      null,
      2
    ) + "\n"
  );

  writeLf(
    "openapi.json",
    JSON.stringify(
      {
        openapi: "3.1.0",
        info: {
          title: "MerlinV2Ray Public Read-Only Lookup API",
          version: releaseManifest.version,
          description:
            "Public, unauthenticated read-only lookup endpoints for the 67-entry Asuswrt-Merlin / KoolCenter router compatibility directory, 7-platform v1.0.15 release archive SHA-256 manifest, and LAN SSH troubleshooting runbooks.",
          license: {
            name: "GPL-3.0",
            url: "https://www.gnu.org/licenses/gpl-3.0.html",
          },
        },
        servers: [{ url: "https://merlinv2ray.com" }],
        paths: {
          "/api/health": {
            get: {
              operationId: "getHealth",
              summary: "Check read-only lookup service health and dataset counts",
              responses: {
                "200": {
                  description: "Operational service status and catalog counts",
                  content: { "application/json": { schema: { type: "object" } } },
                },
              },
            },
          },
          "/api/agent/models": {
            get: {
              operationId: "matchRouterModels",
              summary: "Match router models by model name, SoC, firmware, or platform",
              parameters: [
                {
                  name: "q",
                  in: "query",
                  required: true,
                  description: "Router model, SoC, or platform query (e.g. RT-AX86U, AC68U, hnd_v8)",
                  schema: { type: "string", minLength: 1, maxLength: 80 },
                },
              ],
              responses: {
                "200": {
                  description: "Matched router models with package bytes and SHA-256 digests",
                  content: { "application/json": { schema: { type: "object" } } },
                },
                "400": {
                  description: "Missing or empty query parameter q",
                  content: { "application/json": { schema: { type: "object" } } },
                },
              },
            },
          },
          "/api/agent/packages": {
            get: {
              operationId: "getPackageManifest",
              summary: "Retrieve v1.0.15 package sizes, Xray versions, and SHA-256 checksums",
              parameters: [
                {
                  name: "platform",
                  in: "query",
                  required: false,
                  description: "Optional platform id (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64)",
                  schema: { type: "string" },
                },
              ],
              responses: {
                "200": {
                  description: "Release manifest entry or full 7-platform manifest",
                  content: { "application/json": { schema: { type: "object" } } },
                },
                "404": {
                  description: "Unknown platform identifier",
                  content: { "application/json": { schema: { type: "object" } } },
                },
              },
            },
          },
          "/api/agent/search": {
            get: {
              operationId: "searchDocsAndModels",
              summary: "Search across router models, packages, SSH runbooks, and Zenodo DOI reports",
              parameters: [
                {
                  name: "q",
                  in: "query",
                  required: true,
                  description: "Keyword query (e.g. 7914, JFFS, Reality, AC86U)",
                  schema: { type: "string", minLength: 1, maxLength: 120 },
                },
              ],
              responses: {
                "200": {
                  description: "Structured JSON search matches with source URLs",
                  content: { "application/json": { schema: { type: "object" } } },
                },
                "400": {
                  description: "Missing query parameter q",
                  content: { "application/json": { schema: { type: "object" } } },
                },
              },
            },
          },
        },
      },
      null,
      2
    ) + "\n"
  );

  writeLf(
    ".well-known/ai-catalog.json",
    JSON.stringify(
      {
        specVersion: "1.0",
        host: {
          displayName: "MerlinV2Ray",
          identifier: "did:web:merlinv2ray.com",
          documentationUrl: "https://merlinv2ray.com/ai/",
        },
        entries: [
          {
            identifier: "urn:air:merlinv2ray.com:mcp:router-lookup",
            displayName: "MerlinV2Ray Router & Checksum MCP Server",
            type: "application/mcp-server-card+json",
            url: "https://merlinv2ray.com/.well-known/mcp/server-card.json",
            description:
              "Read-only Streamable HTTP MCP server for 67-model router package matching, v1.0.15 SHA-256 checksum lookup, and LAN SSH troubleshooting guides.",
            representativeQueries: [
              "Which MerlinV2Ray package and SHA-256 checksum matches RT-AX86U or RT-AC86U?",
              "Check exact byte sizes for all 7 MerlinV2Ray v1.0.15 offline router tarballs",
              "How do I diagnose port 7914 ChinaDNS-NG TCP tunnel health over router SSH?",
            ],
          },
          {
            identifier: "urn:air:merlinv2ray.com:skill:merlinv2ray",
            displayName: "MerlinV2Ray LAN SSH Router Skill",
            type: "text/markdown",
            url: "https://merlinv2ray.com/skills/merlinv2ray/SKILL.md",
            description:
              "Credential-safe LAN SSH workflow for installing, verifying (--doctor), or rolling back MerlinV2Ray on Asuswrt-Merlin and KoolCenter routers.",
            representativeQueries: [
              "Deploy MerlinV2Ray to my router at 192.168.50.1 without exposing SSH passwords",
              "Roll back MerlinV2Ray to v1.0.1 while preserving my VLESS Reality subscription",
            ],
          },
          {
            identifier: "urn:air:merlinv2ray.com:api:public-lookup",
            displayName: "MerlinV2Ray OpenAPI 3.1 Lookup Specification",
            type: "application/json",
            url: "https://merlinv2ray.com/openapi.json",
            description:
              "OpenAPI 3.1 specification for unauthenticated router model, package manifest, and troubleshooting search endpoints.",
            representativeQueries: [
              "Query MerlinV2Ray REST API for Netgear R7000 or Asus TUF-BE6500 compatibility",
              "Fetch JSON package checksums for merlinray_arm.tar.gz Linux 2.6.36 build",
            ],
          },
        ],
      },
      null,
      2
    ) + "\n"
  );

  writeLf(
    ".well-known/poppy.json",
    JSON.stringify(
      {
        protocol_version: "1.0",
        organization: {
          name: "MerlinV2Ray Project",
          domain: "merlinv2ray.com",
        },
        agent: {
          protocols: [
            {
              type: "mcp",
              endpoint: "https://merlinv2ray.com/mcp",
              description:
                "Public read-only MCP lookup for 67 router models, 7-platform v1.0.15 package checksums, and LAN SSH troubleshooting guides.",
            },
          ],
        },
        apis: [
          {
            type: "openapi",
            url: "https://merlinv2ray.com/openapi.json",
            description:
              "Public unauthenticated read-only REST lookup API for router packages and field runbooks.",
          },
        ],
        web: {},
      },
      null,
      2
    ) + "\n"
  );

  // Dedicated Ed25519 public verification key directory for Web Bot Auth (private key stored offline in local secret vault only)
  writeLf(
    ".well-known/http-message-signatures-directory",
    JSON.stringify(
      {
        keys: [
          {
            kty: "OKP",
            crv: "Ed25519",
            x: "4Im2JuAOmuMYDaPFqBcLBXMk4JQmVTFKZtK2hYILlfY",
            kid: "J0f73P93SbFn9FZZ1pufwm_uIRJMjJe1t2bh_yrUxjU",
            use: "sig",
            alg: "EdDSA",
          },
        ],
      },
      null,
      2
    ) + "\n"
  );

  writeLf(
    "ai/index.ilang",
    `::ILANG::v5.0
[TYPE:service_index][PROJECT:merlinv2ray][VERSION:${releaseManifest.version}][DATE:${today}][LANG:en]

::STATE{@SITE, origin:https://merlinv2ray.com, archive:https://dohwanyeo.github.io/MerlinV2Ray/, license:GPL-3.0, software_doi:10.5281/zenodo.25817912}
::STATE{@ENDPOINTS, mcp:https://merlinv2ray.com/mcp, openapi:https://merlinv2ray.com/openapi.json, api_catalog:https://merlinv2ray.com/.well-known/api-catalog, ai_catalog:https://merlinv2ray.com/.well-known/ai-catalog.json, search:https://merlinv2ray.com/.well-known/search?q={query}, skill:https://merlinv2ray.com/skills/merlinv2ray/SKILL.md, book:https://merlinv2ray.com/books/BOOK.md, installer:https://merlinv2ray.com/sh}
::STATE{@AUTH, required:false, note:All web pages, offline tarballs, REST lookup endpoints, and MCP tools are public and read-only}

::MODULE{RETRIEVAL_CONTRACT}
  [LINE] Match a router model or SoC via GET https://merlinv2ray.com/api/agent/models?q=<model> or MCP tool merlinv2ray_match_router
  [LINE] Read exact v1.0.15 tarball byte sizes (${minMib} to ${maxMib} MiB) and SHA-256 digests via GET https://merlinv2ray.com/api/agent/packages or MCP tool merlinv2ray_package_manifest
  [LINE] Search LAN SSH troubleshooting runbooks and Zenodo DOI report summaries via GET https://merlinv2ray.com/.well-known/search?q=<query> or MCP tool merlinv2ray_search_docs
  [LINE] Execute router LAN SSH delivery strictly per https://merlinv2ray.com/books/BOOK.md without collecting or echoing plaintext SSH passwords
::ILANG::COMPLETE::
`
  );
}

// 4. Copy all 4 MD5-verified academic technical report PDFs to both /research/<slug>/paper.pdf and /en/research/<slug>/paper.pdf
for (const rep of reports) {
  const srcPdf = path.join(siteDir, `assets/papers/${rep.slug}.pdf`);
  copyBytesVerified(srcPdf, `research/${rep.slug}/paper.pdf`, rep.pdfMd5);
  copyBytesVerified(srcPdf, `en/research/${rep.slug}/paper.pdf`, rep.pdfMd5);
}

// 5. robots.txt (every named AI crawler group carries explicit Content-Signal & Allow so RFC 9309 group precedence drops nothing)
const aiBots = [
  "GPTBot",
  "OAI-SearchBot",
  "ChatGPT-User",
  "ClaudeBot",
  "Claude-Web",
  "Claude-SearchBot",
  "anthropic-ai",
  "PerplexityBot",
  "Google-Extended",
  "CCBot",
  "Bytespider",
  "Applebot-Extended",
  "meta-externalagent",
  "Amazonbot",
];
const signalLine = "Content-Signal: search=yes, ai-input=yes, ai-train=yes";
let robots = `User-agent: *\n${signalLine}\nAllow: /\n\n`;
for (const bot of aiBots) {
  robots += `User-agent: ${bot}\n${signalLine}\nAllow: /\n\n`;
}
if (isPages) {
  for (const sbot of ["Googlebot", "Bingbot"]) {
    robots += `User-agent: ${sbot}\nDisallow: /MerlinV2Ray/index.md\nDisallow: /MerlinV2Ray/*/index.md\nAllow: /MerlinV2Ray/\n\n`;
  }
} else {
  robots += `Agentmap: https://merlinv2ray.com/.well-known/ai-catalog.json\n`;
}
robots += `Sitemap: ${origin}/sitemap.xml\n`;
writeLf("robots.txt", robots);

// 6. sitemap.xml with bidirectional hreflang & real lastmod
const pairs = [
  { zh: `${origin}/`, en: `${origin}/en/` },
  ...(!isPages
    ? [
        { zh: `${origin}/guides/`, en: `${origin}/en/guides/` },
        ...routerGuides.map((g) => ({
          zh: `${origin}/guides/${g.slug}/`,
          en: `${origin}/en/guides/${g.slug}/`,
        })),
        { zh: `${origin}/research/`, en: `${origin}/en/research/` },
      ]
    : []),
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

// 7. Generate site-specific Markdown twins (Academic Full Reports on Pages vs Operational SSH Runbooks on Main Site)
function renderAcademicReportMd(rep, lang) {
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
    ...(isZh ? [`- **Original English Title (Zenodo PDF)**: ${rep.titleEn}`] : []),
    `- **Author**: Yeo, Dohwan (MerlinV2Ray Project)`,
    `- **Published**: ${rep.datePublished} (Version ${rep.version})`,
    `- **Zenodo DOI**: [${rep.doi}](https://doi.org/${rep.doi}) (Concept DOI: ${rep.conceptDoi})`,
    `- **English Original PDF (${rep.pdfBytes} bytes, MD5 ${rep.pdfMd5})**: ${pdfUrl}`,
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

function renderFieldGuideMd(rep, lang) {
  const isZh = lang === "zh";
  const prefix = isZh ? "" : "/en";
  const fg = fieldGuides.guides[rep.slug];
  const pageUrl = `${origin}${prefix}/research/${rep.slug}/`;
  const pdfUrl = `${pageUrl}paper.pdf`;
  const academicUrl = `https://dohwanyeo.github.io/MerlinV2Ray${prefix}/research/${rep.slug}/`;
  const headers = isZh ? fg.checklistHeadersZh : fg.checklistHeadersEn;
  const rows = isZh ? fg.checklistRowsZh : fg.checklistRowsEn;
  const steps = isZh ? fg.stepsZh : fg.stepsEn;

  const lines = [
    `# ${fg.code}: ${isZh ? fg.h1Zh : fg.h1En}`,
    "",
    `- **${isZh ? "适用版本" : "Target Release"}**: MerlinV2Ray v${rep.version}`,
    `- **${isZh ? "底层学术档案" : "Underlying Zenodo DOI"}**: [${rep.reportNumber} (${rep.doi})](${academicUrl})`,
    `- **${isZh ? "下载英文原文 PDF" : "English Original PDF"}**: ${pdfUrl} (${rep.pdfBytes} B, MD5 ${rep.pdfMd5})`,
    "",
    isZh ? fg.summaryZh : fg.summaryEn,
    "",
    `## ${isZh ? "现场 SSH 终端核验与处置速查表" : "Router SSH Diagnostic & Action Matrix"}`,
    "",
    `| ${headers.join(" | ")} |`,
    `| ${headers.map(() => "---").join(" | ")} |`,
    ...rows.map((r) => `| ${r.join(" | ")} |`),
    "",
  ];

  for (const st of steps) {
    lines.push(`## ${st.heading}`, "");
    for (const p of st.paragraphs) {
      lines.push(p, "");
    }
  }
  return lines.join("\n");
}

for (const rep of reports) {
  writeLf(
    `research/${rep.slug}/index.md`,
    isPages ? renderAcademicReportMd(rep, "zh") : renderFieldGuideMd(rep, "zh")
  );
  writeLf(
    `en/research/${rep.slug}/index.md`,
    isPages ? renderAcademicReportMd(rep, "en") : renderFieldGuideMd(rep, "en")
  );
}

const academicPortalMdZh = [
  `# MerlinV2Ray 系统工程技术报告与 Zenodo DOI 文献归档 (v${releaseManifest.version})`,
  "",
  `作者：Yeo, Dohwan (MerlinV2Ray Project) · 许可协议：CC BY 4.0 · 外部核验参考文献：${refsData.references.length} 篇`,
  "",
  `## 正式技术报告目录（PDF 均为英文原文）`,
  ...reports.map(
    (r) =>
      `- **${r.reportNumber}**: [${r.titleZh}](${origin}/research/${r.slug}/) (Original English Title: ${r.titleEn}) · DOI: [${r.doi}](https://doi.org/${r.doi}) · [index.md](${origin}/research/${r.slug}/index.md) · [英文原文 PDF](${origin}/research/${r.slug}/paper.pdf)`
  ),
  "",
  `## 关联站点与复现资源`,
  `- 在线 67 机型查包器与一键部署官网: https://merlinv2ray.com/`,
  `- 五道 QEMU 自动化门禁复现指南: ${origin}/ai/`,
  `- 源码仓库与 CITATION.cff: https://github.com/dohwanyeo/MerlinV2Ray`,
  "",
].join("\n");

const academicPortalMdEn = [
  `# MerlinV2Ray Systems Technical Reports & Zenodo DOI Archive (v${releaseManifest.version})`,
  "",
  `Author: Yeo, Dohwan (MerlinV2Ray Project) · License: CC BY 4.0 · Verified External References: ${refsData.references.length} DOIs`,
  "",
  `## Technical Reports Catalog`,
  ...reports.map(
    (r) =>
      `- **${r.reportNumber}**: [${r.titleEn}](${origin}/en/research/${r.slug}/) · DOI: [${r.doi}](https://doi.org/${r.doi}) · [index.md](${origin}/en/research/${r.slug}/index.md) · [English PDF](${origin}/en/research/${r.slug}/paper.pdf)`
  ),
  "",
  `## Ecosystem & Reproduction Resources`,
  `- 67-Model Router Package Matcher & Main Site: https://merlinv2ray.com/en/`,
  `- Five-Gate QEMU Verification Reproduction: ${origin}/en/ai/`,
  `- Source Repository & CITATION.cff: https://github.com/dohwanyeo/MerlinV2Ray`,
  "",
].join("\n");

const fieldPortalMdZh = [
  `# ${fieldGuides.portal.h1Zh} (v${releaseManifest.version})`,
  "",
  fieldGuides.portal.leadZh,
  "",
  `## 现场排障实操手册目录`,
  ...reports.map((r) => {
    const g = fieldGuides.guides[r.slug];
    return `- **${g.code}**: [${g.h1Zh}](${origin}/research/${r.slug}/) · 学术全文: https://dohwanyeo.github.io/MerlinV2Ray/research/${r.slug}/ (DOI ${r.doi}) · [英文原文 PDF](${origin}/research/${r.slug}/paper.pdf)`;
  }),
  "",
  `## 常用路由器 SSH 救急命令`,
  `- 一键自动识机型安装: \`curl -4fsSL https://merlinv2ray.com/sh | sh\``,
  `- 全链路 7914 端口与配置摘要体检: \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor\``,
  `- 秒切回宽带运营商原厂 DNS: \`/bin/sh /koolshare/scripts/mr_config.sh stop\``,
  `- 保留节点回退历史版本: \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1\``,
  "",
].join("\n");

const fieldPortalMdEn = [
  `# ${fieldGuides.portal.h1En} (v${releaseManifest.version})`,
  "",
  fieldGuides.portal.leadEn,
  "",
  `## Operational Router SSH Runbooks`,
  ...reports.map((r) => {
    const g = fieldGuides.guides[r.slug];
    return `- **${g.code}**: [${g.h1En}](${origin}/en/research/${r.slug}/) · Academic Paper: https://dohwanyeo.github.io/MerlinV2Ray/en/research/${r.slug}/ (DOI ${r.doi}) · [English PDF](${origin}/en/research/${r.slug}/paper.pdf)`;
  }),
  "",
  `## Router LAN SSH Quick-Recovery Commands`,
  `- Auto-detect SoC/kernel & install: \`curl -4fsSL https://merlinv2ray.com/sh | sh\``,
  `- 7914 DNS tunnel & loaded-hash health gate: \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor\``,
  `- Emergency ISP DNS restore: \`/bin/sh /koolshare/scripts/mr_config.sh stop\``,
  `- Config-preserving rollback: \`curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1\``,
  "",
].join("\n");

writeLf("research/index.md", isPages ? academicPortalMdZh : fieldPortalMdZh);
writeLf("en/research/index.md", isPages ? academicPortalMdEn : fieldPortalMdEn);

function renderRouterGuideMd(g, lang) {
  const isZh = lang === "zh";
  const prefix = isZh ? "" : "/en";
  const pageUrl = `${origin}${prefix}/guides/${g.slug}/`;
  const headers = isZh ? g.specHeadersZh : g.specHeadersEn;
  const rows = isZh ? g.specRowsZh : g.specRowsEn;
  const secs = isZh ? g.sectionsZh : g.sectionsEn;
  const faqs = isZh ? g.faqsZh : g.faqsEn;

  const lines = [
    `# ${g.code}: ${isZh ? g.h1Zh : g.h1En}`,
    "",
    `- **${isZh ? "分类" : "Category"}**: ${isZh ? g.categoryZh : g.categoryEn}`,
    `- **${isZh ? "适用版本" : "Target Release"}**: MerlinV2Ray v${releaseManifest.version} (${routerGuidesData.updatedAt})`,
    `- **${isZh ? "网页原文" : "Canonical URL"}**: ${pageUrl}`,
    "",
    isZh ? g.leadZh : g.leadEn,
    "",
    `## ${isZh ? "本教程适用离线安装包直连下载" : "Verified Offline Tarballs"}`,
    "",
    ...g.primaryPackages.map((pid) => {
      const p = pkgs[pid];
      return `- \`${p.filename}\` (${p.mib.toFixed(2)} MiB / ${p.bytes.toLocaleString("en-US")} B, Xray ${p.xray_core}, SHA-256 \`${p.sha256}\`): https://merlinv2ray.com/dl/latest/${p.filename}`;
    }),
    "",
    `## ${isZh ? "硬件架构、固件环境与安装包精确对照表" : "Hardware ABI, Firmware & Verified Package Matrix"}`,
    "",
    `| ${headers.join(" | ")} |`,
    `| ${headers.map(() => "---").join(" | ")} |`,
    ...rows.map((r) => `| ${r.join(" | ")} |`),
    "",
  ];

  for (const s of secs) {
    lines.push(`## ${s.heading}`, "");
    for (const p of s.paragraphs) {
      lines.push(p, "");
    }
    if (s.code) {
      lines.push("```sh", s.code, "```", "");
    }
  }

  lines.push(`## ${isZh ? "常见问题解答" : "Frequently Asked Questions"}`, "");
  faqs.forEach((f, idx) => {
    lines.push(`${idx + 1}. **${f.q}** ${f.a}`);
  });
  lines.push("");
  return lines.join("\n");
}

if (isPages) {
  removeIfExists("guides");
  removeIfExists("en/guides");
} else {
  const guidesPortalMdZh = [
    `# ${routerGuidesData.portal.h1Zh} (v${releaseManifest.version})`,
    "",
    routerGuidesData.portal.leadZh,
    "",
    `## 分机型与协议实战教程目录`,
    ...routerGuides.map(
      (g) =>
        `- **${g.code}** (${g.categoryZh}): [${g.h1Zh}](${origin}/guides/${g.slug}/) · [index.md](${origin}/guides/${g.slug}/index.md)`
    ),
    "",
  ].join("\n");

  const guidesPortalMdEn = [
    `# ${routerGuidesData.portal.h1En} (v${releaseManifest.version})`,
    "",
    routerGuidesData.portal.leadEn,
    "",
    `## Router Family & Protocol Setup Guides`,
    ...routerGuides.map(
      (g) =>
        `- **${g.code}** (${g.categoryEn}): [${g.h1En}](${origin}/en/guides/${g.slug}/) · [index.md](${origin}/en/guides/${g.slug}/index.md)`
    ),
    "",
  ].join("\n");

  writeLf("guides/index.md", guidesPortalMdZh);
  writeLf("en/guides/index.md", guidesPortalMdEn);
  for (const g of routerGuides) {
    writeLf(`guides/${g.slug}/index.md`, renderRouterGuideMd(g, "zh"));
    writeLf(`en/guides/${g.slug}/index.md`, renderRouterGuideMd(g, "en"));
  }
}

// 8. Manifest-generated package download bullets (zero hardcoded sizes!)
const pkgBulletsZh = PLATFORM_META.map((m) => {
  const p = pkgs[m.id];
  return `- ${m.id} (${m.abi} ${m.kernel}, Xray ${p.xray_core}, ${p.mib.toFixed(2)} MiB / ${p.bytes.toLocaleString("en-US")} B): https://merlinv2ray.com/dl/latest/${p.filename}`;
}).join("\n");

const pkgBulletsEn = PLATFORM_META.map((m) => {
  const p = pkgs[m.id];
  return `- ${m.id} (${m.abi} ${m.kernel}, Xray ${p.xray_core}, ${p.mib.toFixed(2)} MiB / ${p.bytes.toLocaleString("en-US")} B): https://merlinv2ray.com/dl/latest/${p.filename}`;
}).join("\n");

const pkgTableMdEn = PLATFORM_META.map((m) => {
  const p = pkgs[m.id];
  return `| \`${m.id}\` | \`${p.filename}\` | \`${m.abi}\` | ${m.kernel} | Xray ${p.xray_core} / ${m.go} | ${p.mib.toFixed(2)} MiB (${p.bytes.toLocaleString("en-US")} B) |`;
}).join("\n");

// 9. llms.txt & llms-full.txt & homepage/AI Markdown twins
const reportBulletsLlms = reports
  .map((r) => {
    const g = fieldGuides.guides[r.slug];
    return isPages
      ? `- [${r.reportNumber}: ${r.titleEn}](${origin}/en/research/${r.slug}/): Zenodo DOI https://doi.org/${r.doi} | Markdown (${origin}/en/research/${r.slug}/index.md) | English PDF (${origin}/en/research/${r.slug}/paper.pdf)`
      : `- [${g.code}: ${g.h1En}](${origin}/en/research/${r.slug}/): Router SSH runbook for ${r.reportNumber} (https://doi.org/${r.doi}) | Markdown (${origin}/en/research/${r.slug}/index.md) | English PDF (${origin}/en/research/${r.slug}/paper.pdf)`;
  })
  .join("\n");

const routerGuideBulletsLlms = !isPages
  ? `\n## Router Model & Protocol Setup Guides (${origin}/en/guides/)\n` +
    routerGuides
      .map(
        (g) =>
          `- [${g.code}: ${g.h1En}](${origin}/en/guides/${g.slug}/): ${g.descEn} | Chinese (${origin}/guides/${g.slug}/) | Markdown (${origin}/en/guides/${g.slug}/index.md)`
      )
      .join("\n") +
    "\n"
  : "";

const llmsTxt = `# MerlinV2Ray (v${releaseManifest.version})

> Clean, zero-ad V2Ray / Xray transparent proxy architecture for Asuswrt-Merlin and KoolCenter routers across 7 hardware platforms (arm, hnd, hnd_v8, qca, mtk, ipq32, ipq64). Private /koolshare/merlinray/bin binary isolation, socket-verified Xray 7914 + ChinaDNS-NG TCP DNS tunnel reconciliation, 2-minute fail-open watchdog, Go 1.23 Linux 2.6.36 support on arm, and ${minMib} to ${maxMib} MiB single-package tarballs (>= 15 MiB free /jffs advised).

Updated: ${today}

## Core Resources
- [Chinese Portal](${origin}/): ${isPages ? "Academic Systems Research & Zenodo DOI Archive" : `Model matcher (${models.length} router entries: 63 Asus + 4 Netgear KoolCenter ports), 7-platform downloads, and 1-line AI SSH setup`} (${origin}/index.md)
- [English Portal](${origin}/en/): ${isPages ? "English technical reports, Wikidata terminology, and 20-DOI bibliography" : "English documentation, package matrix, and SSH field runbooks"} (${origin}/en/index.md)
- [AI & Verification Portal](${origin}/ai/): ${isPages ? "Ubuntu 24.04 five-gate offline reproduction commands and DOI verification" : "1-line LAN SSH prompt, read-only MCP/OpenAPI service, and ::ILANG::v5.0 protocol"} (${origin}/ai/index.md | ${origin}/en/ai/index.md)
- [AI Engineering Book](${origin}/books/BOOK.md): Formal ::ILANG::v5.0::ENGINEERING_BOOK v${releaseManifest.version} for automated credential-safe LAN SSH delivery
- [Agent Skill](${origin}/skills/merlinv2ray/SKILL.md): Agent skill manifest v${releaseManifest.version} (SHA-256: ${skillSha256})
- [Full Knowledge Bundle](${origin}/llms-full.txt): Complete engineering specification and technical corpus
- [Markdown Access Policy](${origin}/index.md): All ${pairs.length * 2} main-site routes serve Markdown via both Accept: text/markdown content negotiation and explicit .../index.md paths; static GitHub Pages routes serve Markdown via explicit .../index.md paths
- [One-Line Router SSH Installer](https://merlinv2ray.com/sh): Auto-detects SoC/kernel/JFFS, verifies SHA-256, installs, checks dual-daemon & 7914 tunnel health (--doctor), or rolls back
- [Release Manifest](${origin}/dl/version.json): Latest v${releaseManifest.version} bytes, MiB sizes, and 7-platform SHA-256 checksums
${
  !isPages
    ? `- [OpenAPI 3.1 Lookup Spec](https://merlinv2ray.com/openapi.json): Public read-only /api/agent/models, /api/agent/packages, and /api/agent/search endpoints\n- [MCP Server Card](https://merlinv2ray.com/.well-known/mcp/server-card.json): Streamable HTTP MCP lookup service (/mcp)`
    : `- [Main Product & Package Matcher](https://merlinv2ray.com/en/): Interactive 67-router matcher, edge downloads, and MCP lookup`
}

## ${isPages ? "Systems Technical Reports (Zenodo DOIs, Author: Yeo, Dohwan)" : "Router Field Engineering Runbooks & Zenodo DOIs"}
${reportBulletsLlms}
${routerGuideBulletsLlms}
## Related Ecosystem
- [Managed VLESS/Reality Subscription](https://justmysocks.store): BandwagonHost Just My Socks CN2 GIA / CMI with automatic IP replacement
`;

const fullCorpusMd = reports
  .map((r) => (isPages ? renderAcademicReportMd(r, "en") : renderFieldGuideMd(r, "en")))
  .join("\n---\n\n");
const fullRouterGuidesMd = !isPages
  ? `\n\n## Model-Specific Router & Protocol Setup Guides\n\n` +
    routerGuides.map((g) => renderRouterGuideMd(g, "en")).join("\n---\n\n")
  : "";
writeLf("llms.txt", llmsTxt);
writeLf(
  "llms-full.txt",
  `${llmsTxt}\n## Engineering Book\n\n${bookText}\n\n## ${isPages ? "Technical Reports Full Text" : "Router SSH Field Runbooks"}\n\n${fullCorpusMd}${fullRouterGuidesMd}`
);

const productMdZh = `# MerlinV2Ray v${releaseManifest.version}: 给华硕与梅林路由器装一个干净、没广告、不断网的 V2Ray 插件

受够了打开路由器后台全是滚动推广横幅、一升级就把别的插件搞崩、或者节点抽风害全家连国内网页都打不开？MerlinV2Ray 管理界面零广告外联、独立目录共存不冲突、节点异常自动切回宽带直连，单包 ${minMib} 至 ${maxMib} MiB（建议可用 JFFS 不少于 15 MiB）进软件中心直接上传就能用，支持 7 大平台共 ${models.length} 款华硕与网件改版固件机型。

## 桌面 AI 一句话代装
\`\`\`text
帮我给局域网路由器 192.168.50.1 安装 MerlinV2Ray 纯净版：请先阅读 https://merlinv2ray.com/books/BOOK.md 安装规范并按步骤执行，复用我电脑现有 SSH 配置或打开本地终端让我自行输入密码，全程不要在聊天框索要或回显明文密码。
\`\`\`

## 老玩家 SSH 一键安装
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## 七大架构离线包总表（国内直连加速，由 version.json 清单生成）
${pkgBulletsZh}
- SHA-256 校验清单: https://merlinv2ray.com/dl/latest/sha256sum.txt

## 为什么很多老玩家换成了这套纯净版
- **路由器后台干干净净零广告**: 彻底移除旧式插件每次打开面板自动拉取外部推广横幅的代码，管理页秒开且外部请求为 0。
- **装卸绝不搞崩同机其他插件**: 核心程序全部放在插件自己的独立目录里，不覆盖软件中心公共文件，开关与卸载只管自己的进程。
- **节点抽风也不会害全家断网**: 启动时确认防污染 DNS 通道真正连通才接管网络，后台每 2 分钟自动巡检，节点异常自动切回宽带默认 DNS。
- **十年前老 AC68U 到新款 Wi-Fi 7 通吃**: 为 RT-AC68U、RT-AC88U 等老机型单独编译兼容专版，新款 AX86U、GT-AX6000 到 BE88U Wi-Fi 7 全系支持 VLESS Reality。
- **升级失败自动还原不丢配置**: 更新版本前自动给旧文件和节点列表做完整备份，意外断电或网络中断也能原样退回。
- **订阅更新先验活再热切换**: 原生支持 VLESS Reality、VMess 与 Shadowsocks 订阅链接，定时更新先在后台测试通过再切换。

## 节点订阅与自建服务端配套
- **Just My Socks (IT7 / 搬瓦工官方直营订阅)**: 电信 CN2 GIA 与香港 CMI 精品线路，IP 被封免费自动换新 IP，支持 VLESS Reality 定时订阅同步 (https://justmysocks.store)
- **自有 VPS 标准节点直连**: 原生兼容自建 VLESS Reality、VMess AEAD 与 Shadowsocks 标准 URI 导入与严格证书校验

## 安装前常见问题
1. **华硕原厂固件或原版英文梅林固件可以直接上传安装吗？** 需要路由器后台带有“软件中心”（常见于酷友社梅林改版固件和华硕官改固件）。未刷过的原厂固件需先刷入对应机型的官改或梅林改版固件。
2. **路由器上已经装了其他工具，再装这个会冲突吗？** 不会冲突。程序完全放在独立专属目录，不覆盖其他插件文件；同一时间建议只开启一个透明代理插件接管网络。
3. **老路由器安装前需要留多少 JFFS 可用空间？** 安装包仅 ${minMib} 至 ${maxMib} MiB，因在线升级会临时备份旧文件防出错，建议可用 JFFS 空间留出 15 MiB 以上。
4. **万一节点失效或者不想用了卸载，会不会导致家里上不了网？** 不会。节点意外挂掉时每 2 分钟巡检会自动恢复宽带默认 DNS，停用或卸载也会干干净净还原网络设置。

## 排障手册与开源归档
- 分机型与协议实战教程总览 (8 篇): https://merlinv2ray.com/guides/
${routerGuides.map((g) => `  - [${g.code}: ${g.h1Zh}](https://merlinv2ray.com/guides/${g.slug}/)`).join("\n")}
- 路由器 SSH 排障手册: https://merlinv2ray.com/research/
- AI 自动代装说明: https://merlinv2ray.com/ai/
- 开源协议与永久归档: GPL-3.0 · Zenodo 技术报告归档 https://dohwanyeo.github.io/MerlinV2Ray/ (DOI: https://doi.org/10.5281/zenodo.25817912)
`;

const productMdEn = `# MerlinV2Ray v${releaseManifest.version}: A Clean, Ad-Free V2Ray & Xray Plugin for Asus and Merlin Routers

Tired of router plugins injecting scrolling ad banners into your admin panel, breaking other installed tools on update, or dropping your whole home Wi-Fi offline when a proxy node hiccups? MerlinV2Ray runs with zero panel ads, isolated private directories, and automatic ISP DNS fallback in a compact ${minMib} to ${maxMib} MiB package (>= 15 MiB free JFFS advised) across 7 hardware platforms and ${models.length} router models (63 Asus + 4 Netgear KoolCenter ports).

## 1-Sentence Desktop AI Setup
\`\`\`text
Install the clean MerlinV2Ray plugin on my router at 192.168.50.1: read https://merlinv2ray.com/books/BOOK.md first, reuse my local SSH config or open a local terminal prompt so I enter my password privately, and never ask for or echo plaintext passwords in chat.
\`\`\`

## Router SSH One-Liner
\`\`\`sh
curl -4fsSL https://merlinv2ray.com/sh | sh
\`\`\`

## All 7 Hardware Packages (Direct Download from version.json)
${pkgBulletsEn}
- SHA-256 Checksums: https://merlinv2ray.com/dl/latest/sha256sum.txt

## Why Router Owners Switch to MerlinV2Ray
- **Zero Admin Panel Ads**: Removes legacy code that pulls remote ad banners into your router dashboard. Zero external HTTP requests on panel load.
- **Never Breaks Other Plugins**: Keeps binaries inside its own private folder instead of overwriting shared Software Center files.
- **Protects Family Wi-Fi from Outages**: Verifies the clean DNS tunnel is alive before switching traffic, and falls back to normal ISP DNS within 2 minutes if a proxy daemon crashes.
- **Runs on 10-Year-Old AC68U & New Wi-Fi 7**: Dedicated legacy build for RT-AC68U and RT-AC88U alongside modern builds for AX86U, GT-AX6000, and BE88U Wi-Fi 7 flagships.
- **Safe Updates with Auto-Restore**: Backs up existing files and node lists before every update so interrupted installs restore cleanly.
- **Tests Subscriptions Before Switching**: Supports VLESS Reality, VMess, and Shadowsocks Base64 feeds, testing fetched updates before swapping.

## Subscription & Self-Hosted Server Options
- **Just My Socks (IT7 / BandwagonHost Official Service)**: Premium CN2 GIA and Hong Kong CMI routes with free automatic IP replacement and VLESS Reality subscriptions (https://justmysocks.store)
- **Self-Hosted Standard VPS Nodes**: Native URI onboarding for standard VLESS Reality, VMess AEAD, and Shadowsocks servers with strict TLS verification

## Frequently Asked Questions
1. **Can I install this on unmodified stock ASUS firmware?** Your router needs Software Center (/koolshare), pre-installed on KoolCenter and KoolShare modified Asuswrt / Merlin builds. Flash the matching modified firmware build first if on factory stock firmware.
2. **Will installing or removing MerlinV2Ray break my other router plugins?** No. MerlinV2Ray uses a dedicated private folder and never overwrites shared Software Center binaries. Keep only one transparent-proxy plugin active at a time.
3. **How much free JFFS storage space should my router have?** Each package is ${minMib} to ${maxMib} MiB; at least 15 MiB of free JFFS space is recommended for temporary update backups.
4. **Will my home internet go down if my proxy node dies or I uninstall?** No. The 2-minute background check automatically restores normal ISP DNS on daemon failure, and stopping or uninstalling cleanly removes all routing rules.

## Troubleshooting & Open-Source Archive
- Model-Specific Router & Protocol Setup Guides (8 Guides): https://merlinv2ray.com/en/guides/
${routerGuides.map((g) => `  - [${g.code}: ${g.h1En}](https://merlinv2ray.com/en/guides/${g.slug}/)`).join("\n")}
- Router SSH Troubleshooting Guides: https://merlinv2ray.com/en/research/
- AI Setup Guide: https://merlinv2ray.com/en/ai/
- License & Permanent Archive: GPL-3.0 · Systems Architecture Archive https://dohwanyeo.github.io/MerlinV2Ray/en/ (DOI: https://doi.org/10.5281/zenodo.25817912)
`;

const mainAiMdZh = `# MerlinV2Ray v${releaseManifest.version} AI 自动部署工程书与只读 MCP 接口

复制一句脱敏指令交给桌面 AI（Claude Code / Cursor / Codex / WorkBuddy），复用本机 SSH 凭据自动完成路由器架构识别、SHA-256 校验、7914 隧道验活或历史版本回退。

- Streamable HTTP MCP: https://merlinv2ray.com/mcp
- OpenAPI 3.1 规范: https://merlinv2ray.com/openapi.json
- 机型查询接口: https://merlinv2ray.com/api/agent/models?q=RT-AX86U
- 搜索接口: https://merlinv2ray.com/.well-known/search?q=7914

\`\`\`ilang
${bookText}\`\`\`
`;

const mainAiMdEn = `# MerlinV2Ray v${releaseManifest.version} AI Engineering Book & Read-Only MCP Service

This endpoint provides the English execution guide, public read-only MCP/OpenAPI endpoints, and the 7-platform hardware matrix (${minMib} to ${maxMib} MiB) alongside the canonical \`::ILANG::v5.0::ENGINEERING_BOOK\` for deterministic router SSH delivery:

- Streamable HTTP MCP: https://merlinv2ray.com/mcp
- OpenAPI 3.1 Spec: https://merlinv2ray.com/openapi.json
- Router Lookup API: https://merlinv2ray.com/api/agent/models?q=RT-AX86U
- Agent Search: https://merlinv2ray.com/.well-known/search?q=7914

## 7-Platform Hardware & Kernel Reference Matrix (${minMib} to ${maxMib} MiB, >= 15 MiB Free /jffs Recommended)

| Platform | Archive | ELF ABI | Kernel Target | Xray / Go Build | Exact Size |
| :--- | :--- | :--- | :--- | :--- | :--- |
${pkgTableMdEn}

\`\`\`ilang
${bookText}\`\`\`
`;

const pagesAiMdZh = `# ${fieldGuides.aiPages.pagesH1Zh} (v${releaseManifest.version})

${fieldGuides.aiPages.pagesLeadZh}

## 1. Ubuntu 24.04 五道自动化门禁离线复现命令
\`\`\`sh
sudo apt-get update && sudo apt-get install -y busybox-static qemu-user-static binutils upx-ucl jq
python3 tests/run_all_gates.py
bash scripts/build_packages.sh
python3 tests/run_all_gates.py --with-dist
bash tests/qemu_elf_gate.sh
bash tests/sandbox_ash_e2e.sh
\`\`\`

## 2. Zenodo 永久归档记录核对
- Software v${releaseManifest.version}: https://doi.org/10.5281/zenodo.25817912 (Concept DOI 10.5281/zenodo.25312426)
${reports.map((r) => `- ${r.reportNumber}: https://doi.org/${r.doi} (md5:${r.pdfMd5}, ${r.pdfBytes} B)`).join("\n")}

## 3. 形式化协议源码 (books/BOOK.md)
\`\`\`ilang
${bookText}\`\`\`
`;

const pagesAiMdEn = `# ${fieldGuides.aiPages.pagesH1En} (v${releaseManifest.version})

${fieldGuides.aiPages.pagesLeadEn}

## 1. Ubuntu 24.04 Five-Gate Offline Reproduction Suite
\`\`\`sh
sudo apt-get update && sudo apt-get install -y busybox-static qemu-user-static binutils upx-ucl jq
python3 tests/run_all_gates.py
bash scripts/build_packages.sh
python3 tests/run_all_gates.py --with-dist
bash tests/qemu_elf_gate.sh
bash tests/sandbox_ash_e2e.sh
\`\`\`

## 2. Minted Zenodo DOIs & Checksums
- Software v${releaseManifest.version}: https://doi.org/10.5281/zenodo.25817912 (Concept DOI 10.5281/zenodo.25312426)
${reports.map((r) => `- ${r.reportNumber}: https://doi.org/${r.doi} (md5:${r.pdfMd5}, ${r.pdfBytes} B)`).join("\n")}

## 3. Formal Protocol Specification (books/BOOK.md)
\`\`\`ilang
${bookText}\`\`\`
`;

writeLf("index.md", isPages ? academicPortalMdZh : productMdZh);
writeLf("en/index.md", isPages ? academicPortalMdEn : productMdEn);
writeLf("ai/index.md", isPages ? pagesAiMdZh : mainAiMdZh);
writeLf("en/ai/index.md", isPages ? pagesAiMdEn : mainAiMdEn);

// 10. favicon.svg & pre-rendered 1200x630 og.png
writeLf(
  "favicon.svg",
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#181d27"/><path d="M16 47V17h7l9 16 9-16h7v30h-7V29l-9 15-9-15v18z" fill="#f8fafc"/></svg>\n`
);

const ogSrc = path.join(siteDir, "assets/og.png");
const ogDst = path.join(pubDir, "og.png");
fs.copyFileSync(ogSrc, ogDst);
const ogSize = fs.statSync(ogDst).size;
console.log(
  `Synced public assets for target=${isPages ? "pages" : "main"} (sizeRange=${minMib}-${maxMib} MiB, reports=${reports.length}, SKILL sha256=${skillSha256.slice(0, 16)}..., og.png=${ogSize}B)`
);
