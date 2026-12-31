import modelsData from "../../data/models.json";
import releaseManifest from "../../data/release_manifest.json";
import reportsData from "../../data/research_reports.json";
import fieldGuidesData from "../../data/field_guides.json";
import routerGuidesData from "../../data/router_guides.json";

const REPO_RELEASE_BASE = "https://github.com/dohwanyeo/MerlinV2Ray/releases";
const CANONICAL_HOST = "merlinv2ray.com";
const ORIGIN = `https://${CANONICAL_HOST}`;
const REPORTS = reportsData.reports;
const REPORT_SLUGS = REPORTS.map((r) => r.slug);
const ROUTER_GUIDES = routerGuidesData.guides;
const GUIDE_SLUGS = ROUTER_GUIDES.map((g) => g.slug);

const HTML_ROUTES = new Set([
  "/",
  "/en/",
  "/ai/",
  "/en/ai/",
  "/guides/",
  "/en/guides/",
  ...GUIDE_SLUGS.map((s) => `/guides/${s}/`),
  ...GUIDE_SLUGS.map((s) => `/en/guides/${s}/`),
  "/research/",
  "/en/research/",
  ...REPORT_SLUGS.map((s) => `/research/${s}/`),
  ...REPORT_SLUGS.map((s) => `/en/research/${s}/`),
]);

const SLASHLESS_HTML_DIRS = new Set([
  "/en",
  "/ai",
  "/en/ai",
  "/guides",
  "/en/guides",
  ...GUIDE_SLUGS.map((s) => `/guides/${s}`),
  ...GUIDE_SLUGS.map((s) => `/en/guides/${s}`),
  "/research",
  "/en/research",
  ...REPORT_SLUGS.map((s) => `/research/${s}`),
  ...REPORT_SLUGS.map((s) => `/en/research/${s}`),
]);

const KNOWN_WELL_KNOWN_FILES = new Set([
  "/.well-known/agent-skills/index.json",
  "/.well-known/api-catalog",
  "/.well-known/mcp/server-card.json",
  "/.well-known/ai-catalog.json",
  "/.well-known/poppy.json",
  "/.well-known/http-message-signatures-directory",
]);

const WELL_KNOWN_CONTENT_TYPES = {
  "/.well-known/agent-skills/index.json": "application/json; charset=utf-8",
  "/.well-known/api-catalog": 'application/linkset+json; profile="https://www.rfc-editor.org/info/rfc9727"',
  "/.well-known/mcp/server-card.json": "application/mcp-server-card+json; charset=utf-8",
  "/.well-known/ai-catalog.json": "application/ai-catalog+json; charset=utf-8",
  "/.well-known/poppy.json": "application/json; charset=utf-8",
  "/.well-known/http-message-signatures-directory": "application/http-message-signatures-directory+json; charset=utf-8",
};

const RO_ANNOTATIONS = {
  readOnlyHint: true,
  destructiveHint: false,
  idempotentHint: true,
  openWorldHint: false,
};

const MCP_TOOLS = [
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

// RFC 9110 §12.4.2 Accept quality-value negotiation (never returns Markdown on q=0 or wildcard-only browser headers)
function prefersMarkdown(accept) {
  if (!accept) return false;
  const lower = accept.toLowerCase();
  if (!lower.includes("text/markdown")) return false;
  let mdSeen = false;
  let mdQ = 0;
  let htmlQ = 0;
  for (const part of lower.split(",")) {
    const segs = part.trim().split(";");
    const cleanMime = (segs[0] || "").trim();
    if (!cleanMime) continue;
    let q = 1;
    for (let i = 1; i < segs.length; i += 1) {
      const [k, v] = segs[i].trim().split("=");
      if (k === "q" && v !== undefined) {
        const parsed = Number.parseFloat(v);
        q = Number.isNaN(parsed) ? 0 : Math.max(0, Math.min(1, parsed));
      }
    }
    if (cleanMime === "text/markdown") {
      mdSeen = true;
      mdQ = Math.max(mdQ, q);
    } else if (cleanMime === "text/html" || cleanMime === "application/xhtml+xml") {
      htmlQ = Math.max(htmlQ, q);
    }
  }
  return mdSeen && mdQ > 0 && mdQ >= htmlQ;
}

function isInAppChatUA(ua) {
  return /(MicroMessenger|QQ\/|TIM\/)/i.test(ua || "");
}

function jsonResponse(body, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(body, null, 2) + "\n", {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
      "Cache-Control": "public, max-age=300",
      "X-Content-Type-Options": "nosniff",
      "X-Robots-Tag": "noindex",
      ...extraHeaders,
    },
  });
}

function queryModels(rawQ) {
  const q = String(rawQ || "").trim();
  const needle = q.toLowerCase();
  const tokens = needle.split(/\s+/).filter(Boolean);
  const matches = modelsData
    .filter((m) => {
      const hay = `${m.model} ${m.firmware} ${m.cpu} ${m.arch} ${m.kernel} ${m.platform} ${m.package}`.toLowerCase();
      return tokens.every((tok) => hay.includes(tok));
    })
    .slice(0, 25)
    .map((m) => {
      const pkgMeta = releaseManifest.packages[m.platform] || null;
      return {
        model: m.model,
        firmware: m.firmware,
        cpu: m.cpu,
        arch: m.arch,
        kernel: m.kernel,
        platform: m.platform,
        package: m.package,
        bytes: pkgMeta ? pkgMeta.bytes : null,
        mib: pkgMeta ? pkgMeta.mib : null,
        xray_core: pkgMeta ? pkgMeta.xray_core : null,
        sha256: pkgMeta ? pkgMeta.sha256 : null,
        download_url: `${ORIGIN}/dl/latest/${m.package}`,
        source_url: `${ORIGIN}/#models`,
      };
    });

  return {
    query: q,
    version: releaseManifest.version,
    not_found: matches.length === 0,
    count: matches.length,
    matches,
    source_url: `${ORIGIN}/#models`,
  };
}

function queryPackages(rawPlatform) {
  const plat = String(rawPlatform || "").trim().toLowerCase();
  if (!plat) {
    return {
      ok: true,
      data: {
        version: releaseManifest.version,
        xray_core: releaseManifest.xray_core,
        xray_core_legacy_arm: releaseManifest.xray_core_legacy_arm,
        chinadns_ng: releaseManifest.chinadns_ng,
        packages: releaseManifest.packages,
        source_url: `${ORIGIN}/#packages`,
      },
    };
  }
  const entry = releaseManifest.packages[plat];
  if (!entry) {
    return {
      ok: false,
      error: {
        error: "unknown_platform",
        platform: plat,
        allowed: Object.keys(releaseManifest.packages),
        source_url: `${ORIGIN}/#packages`,
      },
    };
  }
  return {
    ok: true,
    data: {
      version: releaseManifest.version,
      platform: plat,
      ...entry,
      latest_url: `${ORIGIN}/dl/latest/${entry.filename}`,
      source_url: `${ORIGIN}/#packages`,
    },
  };
}

function searchAll(rawQ) {
  const q = String(rawQ || "").trim();
  const tokens = q.toLowerCase().split(/\s+/).filter(Boolean);
  const matches = [];

  for (const m of modelsData) {
    const hay = `${m.model} ${m.firmware} ${m.cpu} ${m.arch} ${m.kernel} ${m.platform} ${m.package}`.toLowerCase();
    if (tokens.length && tokens.every((t) => hay.includes(t))) {
      const p = releaseManifest.packages[m.platform];
      matches.push({
        type: "router_model",
        title: `${m.model} (${m.platform} -> ${m.package})`,
        summary: `${m.cpu} · ${m.arch} · Linux ${m.kernel} · ${p ? `${p.mib.toFixed(2)} MiB (${p.bytes} B, sha256:${p.sha256.slice(0, 16)}...)` : ""}`,
        source_url: `${ORIGIN}/#models`,
        download_url: `${ORIGIN}/dl/latest/${m.package}`,
      });
      if (matches.length >= 12) break;
    }
  }

  for (const [plat, p] of Object.entries(releaseManifest.packages)) {
    const hay = `${plat} ${p.filename} ${p.xray_core} ${p.go_min_kernel} package tarball mib sha256`.toLowerCase();
    if (!tokens.length || tokens.some((t) => hay.includes(t))) {
      matches.push({
        type: "offline_package",
        title: `${p.filename} (${plat}, ${p.mib.toFixed(2)} MiB)`,
        summary: `${p.bytes} bytes · Xray ${p.xray_core} (Linux ${p.go_min_kernel}) · SHA-256 ${p.sha256}`,
        source_url: `${ORIGIN}/#packages`,
        download_url: `${ORIGIN}/dl/latest/${p.filename}`,
      });
    }
  }

  for (const g of ROUTER_GUIDES) {
    const hay = `${g.code} ${g.slug} ${g.categoryZh} ${g.categoryEn} ${g.titleZh} ${g.titleEn} ${g.h1Zh} ${g.h1En} ${g.descZh} ${g.descEn} ${g.matchedModels.join(" ")} ${g.primaryPackages.join(" ")}`.toLowerCase();
    if (!tokens.length || tokens.some((t) => hay.includes(t))) {
      matches.push({
        type: "router_setup_guide",
        title: `${g.code}: ${g.h1En}`,
        summary: g.descEn,
        source_url: `${ORIGIN}/en/guides/${g.slug}/`,
        zh_url: `${ORIGIN}/guides/${g.slug}/`,
      });
    }
  }

  for (const r of REPORTS) {
    const fg = fieldGuidesData.guides[r.slug];
    const hay = `${r.reportNumber} ${r.slug} ${r.titleEn} ${r.titleZh} ${r.keywords.join(" ")} ${fg.code} ${fg.h1En} ${fg.h1Zh} ${fg.summaryEn} ${fg.summaryZh}`.toLowerCase();
    if (!tokens.length || tokens.some((t) => hay.includes(t))) {
      matches.push({
        type: "ssh_field_runbook",
        title: `${fg.code}: ${fg.h1En}`,
        summary: fg.summaryEn,
        source_url: `${ORIGIN}/en/research/${r.slug}/`,
        zh_url: `${ORIGIN}/research/${r.slug}/`,
      });
      matches.push({
        type: "zenodo_technical_report",
        title: `${r.reportNumber}: ${r.titleEn} (DOI ${r.doi})`,
        summary: r.subtitleEn,
        source_url: `https://dohwanyeo.github.io/MerlinV2Ray/en/research/${r.slug}/`,
        doi_url: r.doiUrl,
        pdf_url: `${ORIGIN}/en/research/${r.slug}/paper.pdf`,
      });
    }
  }

  return {
    query: q,
    version: releaseManifest.version,
    not_found: matches.length === 0,
    count: matches.length,
    matches: matches.slice(0, 20),
    source_url: `${ORIGIN}/`,
  };
}

function handleSearchForAgents(request, url) {
  if (request.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, HEAD, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Accept",
      },
    });
  }
  const rawQ = (url.searchParams.get("q") || "").trim();
  const displayQ = rawQ || "MerlinV2Ray v1.0.15 overview";
  const res = searchAll(rawQ);
  const lines = [
    `# Search results for: "${displayQ}"`,
    "",
    `Service: MerlinV2Ray v${releaseManifest.version} (${ORIGIN}) · Matches: ${res.count}`,
    "",
  ];
  if (res.matches.length === 0) {
    lines.push(
      `No direct record matched "${displayQ}". Try a router model (e.g. \`RT-AX86U\`, \`RT-AC86U\`, \`RT-AC68U\`, \`TUF-BE6500\`), platform (\`hnd_v8\`, \`hnd\`, \`arm\`, \`mtk\`, \`ipq64\`), or SSH topic (\`7914\`, \`JFFS\`, \`Reality\`, \`rollback\`).`,
      "",
      `- Full 67-router directory: ${ORIGIN}/#models`,
      `- 7-platform SHA-256 manifest: ${ORIGIN}/api/agent/packages`,
      `- LAN SSH Engineering Book: ${ORIGIN}/books/BOOK.md`
    );
  } else {
    for (const item of res.matches) {
      lines.push(`## [${item.title}](${item.source_url})`, `- Type: \`${item.type}\``, `- Summary: ${item.summary}`);
      if (item.download_url) lines.push(`- Download: ${item.download_url}`);
      if (item.doi_url) lines.push(`- Zenodo DOI: ${item.doi_url}`);
      lines.push("");
    }
  }
  const body = lines.join("\n") + "\n";
  return new Response(request.method === "HEAD" ? null : body, {
    status: 200,
    headers: {
      "Content-Type": "text/markdown; charset=utf-8",
      "Accept-Query": "q",
      "x-markdown-tokens": String(Math.max(1, Math.ceil(body.length / 4))),
      "Access-Control-Allow-Origin": "*",
      "Cache-Control": "public, max-age=120",
      "X-Content-Type-Options": "nosniff",
      "X-Robots-Tag": "noindex",
    },
  });
}

function handleRestApi(request, url) {
  if (request.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, HEAD, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Accept",
      },
    });
  }
  const p = url.pathname;
  if (p === "/api" || p === "/api/") {
    return jsonResponse({
      service: "merlinv2ray",
      version: releaseManifest.version,
      openapi: `${ORIGIN}/openapi.json`,
      mcp: `${ORIGIN}/mcp`,
      endpoints: {
        health: `${ORIGIN}/api/health`,
        models: `${ORIGIN}/api/agent/models?q={model_or_soc}`,
        packages: `${ORIGIN}/api/agent/packages?platform={optional_platform}`,
        search: `${ORIGIN}/api/agent/search?q={keyword}`,
      },
    });
  }
  if (p === "/api/health") {
    return jsonResponse({
      ok: true,
      service: "merlinv2ray",
      version: releaseManifest.version,
      models_count: modelsData.length,
      packages_count: Object.keys(releaseManifest.packages).length,
      guides_count: ROUTER_GUIDES.length,
      reports_count: REPORTS.length,
    });
  }
  if (p === "/api/agent/models") {
    const q = (url.searchParams.get("q") || "").trim();
    if (!q) {
      return jsonResponse(
        {
          error: "missing_query",
          message: "Query parameter q is required, e.g. /api/agent/models?q=RT-AX86U",
        },
        400,
        { "Cache-Control": "no-store" }
      );
    }
    return jsonResponse(queryModels(q));
  }
  if (p === "/api/agent/packages") {
    const plat = url.searchParams.get("platform") || "";
    const out = queryPackages(plat);
    return out.ok ? jsonResponse(out.data) : jsonResponse(out.error, 404, { "Cache-Control": "no-store" });
  }
  if (p === "/api/agent/search") {
    const q = (url.searchParams.get("q") || "").trim();
    if (!q) {
      return jsonResponse(
        {
          error: "missing_query",
          message: "Query parameter q is required, e.g. /api/agent/search?q=7914",
        },
        400,
        { "Cache-Control": "no-store" }
      );
    }
    return jsonResponse(searchAll(q));
  }
  return jsonResponse({ error: "not_found", path: p }, 404, { "Cache-Control": "no-store" });
}

function handleMcpRpcMessage(msg) {
  if (!msg || typeof msg !== "object" || msg.jsonrpc !== "2.0" || typeof msg.method !== "string") {
    return {
      jsonrpc: "2.0",
      id: msg && "id" in msg ? msg.id : null,
      error: { code: -32600, message: "Invalid JSON-RPC 2.0 request" },
    };
  }
  const hasId = Object.prototype.hasOwnProperty.call(msg, "id");
  const { id, method, params } = msg;

  if (!hasId) {
    return null;
  }

  if (method === "initialize") {
    const supported = ["2025-06-18", "2025-03-26", "2024-11-05"];
    const reqVer = params && typeof params.protocolVersion === "string" ? params.protocolVersion : "";
    const protocolVersion = supported.includes(reqVer) ? reqVer : "2025-06-18";
    return {
      jsonrpc: "2.0",
      id,
      result: {
        protocolVersion,
        capabilities: {
          tools: { listChanged: false },
        },
        serverInfo: {
          name: "merlinv2ray-lookup",
          version: releaseManifest.version,
          title: "MerlinV2Ray Router & Package Lookup",
        },
        instructions:
          "Use merlinv2ray_match_router to map Asuswrt-Merlin / KoolCenter router models to verified v1.0.15 offline packages and SHA-256 digests, merlinv2ray_package_manifest to inspect exact archive bytes, and merlinv2ray_search_docs to search LAN SSH runbooks.",
      },
    };
  }

  if (method === "ping") {
    return { jsonrpc: "2.0", id, result: {} };
  }

  if (method === "tools/list") {
    return {
      jsonrpc: "2.0",
      id,
      result: { tools: MCP_TOOLS },
    };
  }

  if (method === "tools/call") {
    const toolName = params && typeof params.name === "string" ? params.name : "";
    const args = params && params.arguments && typeof params.arguments === "object" ? params.arguments : {};

    if (toolName === "merlinv2ray_match_router") {
      const q = typeof args.q === "string" ? args.q.trim() : "";
      if (!q) {
        return {
          jsonrpc: "2.0",
          id,
          error: { code: -32602, message: "Missing required string parameter: q" },
        };
      }
      const data = queryModels(q);
      return {
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify(data, null, 2) }],
          structuredContent: data,
          isError: false,
        },
      };
    }

    if (toolName === "merlinv2ray_package_manifest") {
      const plat = typeof args.platform === "string" ? args.platform.trim() : "";
      const out = queryPackages(plat);
      const payload = out.ok ? out.data : out.error;
      return {
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify(payload, null, 2) }],
          structuredContent: payload,
          isError: !out.ok,
        },
      };
    }

    if (toolName === "merlinv2ray_search_docs") {
      const q = typeof args.q === "string" ? args.q.trim() : "";
      if (!q) {
        return {
          jsonrpc: "2.0",
          id,
          error: { code: -32602, message: "Missing required string parameter: q" },
        };
      }
      const data = searchAll(q);
      return {
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify(data, null, 2) }],
          structuredContent: data,
          isError: false,
        },
      };
    }

    return {
      jsonrpc: "2.0",
      id,
      error: { code: -32602, message: `Unknown tool: ${toolName}` },
    };
  }

  return {
    jsonrpc: "2.0",
    id,
    error: { code: -32601, message: `Method not found: ${method}` },
  };
}

async function handleMcp(request) {
  const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Accept, Mcp-Session-Id, MCP-Protocol-Version",
    "X-Robots-Tag": "noindex",
  };

  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  if (request.method === "GET" || request.method === "HEAD") {
    const accept = (request.headers.get("Accept") || "").toLowerCase();
    if (accept.includes("text/event-stream") && !accept.includes("application/json") && !accept.includes("text/html")) {
      return new Response(null, {
        status: 405,
        headers: { ...corsHeaders, Allow: "POST, OPTIONS" },
      });
    }
    return jsonResponse(
      {
        name: "merlinv2ray-lookup",
        version: releaseManifest.version,
        protocolVersion: "2025-06-18",
        transport: "streamable-http",
        endpoint: `${ORIGIN}/mcp`,
        serverCard: `${ORIGIN}/.well-known/mcp/server-card.json`,
        tools: MCP_TOOLS.map((t) => t.name),
      },
      200,
      { "Cache-Control": "no-store" }
    );
  }

  if (request.method === "DELETE") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  if (request.method !== "POST") {
    return new Response(null, { status: 405, headers: { ...corsHeaders, Allow: "GET, POST, DELETE, OPTIONS" } });
  }

  let parsed;
  try {
    parsed = await request.json();
  } catch {
    return jsonResponse(
      { jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } },
      400,
      { "Cache-Control": "no-store" }
    );
  }

  if (Array.isArray(parsed)) {
    if (parsed.length === 0) {
      return jsonResponse(
        { jsonrpc: "2.0", id: null, error: { code: -32600, message: "Empty batch" } },
        400,
        { "Cache-Control": "no-store" }
      );
    }
    const replies = parsed.map(handleMcpRpcMessage).filter((r) => r !== null);
    if (replies.length === 0) {
      return new Response(null, { status: 202, headers: corsHeaders });
    }
    return jsonResponse(replies, 200, { "Cache-Control": "no-store" });
  }

  const reply = handleMcpRpcMessage(parsed);
  if (reply === null) {
    return new Response(null, { status: 202, headers: corsHeaders });
  }
  return jsonResponse(reply, 200, { "Cache-Control": "no-store" });
}

function renderBrowserGuardHtml(targetUrl) {
  const safeUrl = String(targetUrl).replace(/[&<>"']/g, (c) => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;",
  }[c]));
  return `<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<meta name="robots" content="noindex, follow" />
<title>请在系统浏览器中打开 | MerlinV2Ray</title>
<style>
  body{margin:0;background:#f7f8fa;color:#181d27;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Microsoft YaHei",sans-serif;display:flex;min-height:100vh;align-items:center;justify-content:center;padding:20px;box-sizing:border-box}
  .card{max-width:420px;width:100%;background:#fff;border:2px solid #181d27;border-radius:14px;padding:26px 22px}
  .tag{font-family:monospace;font-size:12px;font-weight:700;color:#2563eb;letter-spacing:.06em}
  h1{font-size:21px;margin:10px 0 8px;line-height:1.35}
  p{font-size:14px;color:#525e70;line-height:1.65;margin:0 0 16px}
  .url{background:#f1f4f9;border:1px solid #d8e0ec;border-radius:8px;padding:10px 12px;font-family:monospace;font-size:12.5px;word-break:break-all;margin-bottom:14px}
  button{width:100%;background:#181d27;color:#fff;border:0;border-radius:8px;padding:11px;font-size:14px;font-weight:600;cursor:pointer}
</style>
</head>
<body>
  <div class="card">
    <div class="tag">BROWSER REQUIRED</div>
    <h1>请点击右上角菜单，选择“在浏览器打开”</h1>
    <p>当前内置窗口限制离线安装包下载与指令复制。请使用 Safari、Chrome 或系统默认浏览器打开，或直接复制下方网址：</p>
    <div class="url" id="u">${safeUrl}</div>
    <button type="button" onclick="navigator.clipboard&&navigator.clipboard.writeText(document.getElementById('u').textContent).then(function(){document.querySelector('button').textContent='已复制网址'})">一键复制网址</button>
  </div>
</body>
</html>`;
}

async function handleEdgeDownload(request, pathname, env, ctx) {
  let upstreamUrl = null;
  let ttl = 600;
  let cacheControl = "public, max-age=600";

  if (
    pathname === "/dl/version.json" ||
    pathname === "/dl/latest/version.json" ||
    pathname === "/dl/version.json.sig" ||
    pathname === "/dl/latest/version.json.sig" ||
    pathname === "/dl/latest/sha256sum.txt" ||
    pathname === "/dl/latest/sha256sum.txt.sig"
  ) {
    const assetRes = await env.ASSETS.fetch(new Request(new URL(pathname, request.url).toString(), { method: "GET" }));
    if (assetRes.ok) {
      const h = new Headers(assetRes.headers);
      h.set("Content-Type", pathname.endsWith(".json") ? "application/json; charset=utf-8" : "text/plain; charset=utf-8");
      h.set("Access-Control-Allow-Origin", "*");
      h.set("Cache-Control", "public, max-age=300");
      h.set("X-Content-Type-Options", "nosniff");
      h.set("X-Robots-Tag", "noindex");
      return new Response(request.method === "HEAD" ? null : assetRes.body, { status: 200, headers: h });
    }
    if (pathname === "/dl/version.json" || pathname === "/dl/latest/version.json") {
      return jsonResponse(releaseManifest, 200, { "Cache-Control": "public, max-age=300" });
    }
    if (pathname === "/dl/version.json.sig") {
      upstreamUrl = `${REPO_RELEASE_BASE}/latest/download/version.json.sig`;
    }
  }

  const mLatest = pathname.match(/^\/dl\/latest\/([a-zA-Z0-9._-]+)$/);
  const mVer = pathname.match(/^\/dl\/(v[0-9]+\.[0-9]+\.[0-9]+)\/([a-zA-Z0-9._-]+)$/);
  if (!upstreamUrl && mLatest) {
    upstreamUrl = `${REPO_RELEASE_BASE}/latest/download/${mLatest[1]}`;
    ttl = 600;
    cacheControl = "public, max-age=600";
  } else if (mVer) {
    upstreamUrl = `${REPO_RELEASE_BASE}/download/${mVer[1]}/${mVer[2]}`;
    ttl = 31536000;
    cacheControl = "public, max-age=31536000, immutable";
  }

  if (!upstreamUrl) {
    return new Response("Not Found\n", { status: 404, headers: { "X-Robots-Tag": "noindex" } });
  }

  const cache = caches.default;
  const cacheUrl = new URL(request.url);
  cacheUrl.searchParams.set("_epoch", "1.0.15");
  const cacheKey = new Request(cacheUrl.toString(), { method: "GET" });
  let resp = await cache.match(cacheKey);
  if (!resp) {
    const upstreamResp = await fetch(upstreamUrl, {
      redirect: "follow",
      headers: { "User-Agent": "MerlinV2Ray-EdgeMirror/1.0.15" },
      cf: { cacheEverything: true, cacheTtl: ttl },
    });
    if (!upstreamResp.ok) {
      return new Response(`Upstream release asset unavailable (${upstreamResp.status})\n`, {
        status: upstreamResp.status === 404 ? 404 : 502,
        headers: { "X-Robots-Tag": "noindex", "Cache-Control": "no-store" },
      });
    }
    const headers = new Headers();
    const fname = pathname.split("/").pop() || "";
    if (fname.endsWith(".tar.gz")) {
      headers.set("Content-Type", "application/gzip");
      headers.set("Content-Disposition", `attachment; filename="${fname}"`);
    } else if (fname.endsWith(".json")) {
      headers.set("Content-Type", "application/json; charset=utf-8");
    } else {
      headers.set("Content-Type", "text/plain; charset=utf-8");
    }
    const cl = upstreamResp.headers.get("content-length");
    if (cl) headers.set("Content-Length", cl);
    headers.set("Cache-Control", cacheControl);
    headers.set("X-Robots-Tag", "noindex");
    headers.set("Access-Control-Allow-Origin", "*");

    resp = new Response(upstreamResp.body, { status: 200, headers });
    if (request.method === "GET" && ctx && typeof ctx.waitUntil === "function") {
      ctx.waitUntil(cache.put(cacheKey, resp.clone()));
    }
  }
  if (request.method === "HEAD") {
    return new Response(null, { status: resp.status, headers: resp.headers });
  }
  return resp;
}

function appendAgentLinkHeaders(headers, origin, pathname) {
  const mdTwin = `${origin}${pathname}index.md`;
  headers.append("Link", `<${mdTwin}>; rel="alternate"; type="text/markdown"`);
  headers.append("Link", `<${origin}/.well-known/api-catalog>; rel="api-catalog"; type="application/linkset+json"`);
  headers.append("Link", `<${origin}/openapi.json>; rel="service-desc"; type="application/json"`);
  headers.append("Link", `<${origin}/llms.txt>; rel="service-doc"; type="text/plain"`);
  headers.append("Link", `<${origin}/.well-known/agent-skills/index.json>; rel="describedby"; type="application/json"`);
  headers.append("Link", `<${origin}/.well-known/agent-skills/index.json>; rel="service-meta"; type="application/json"`);
  headers.append("Link", `<${origin}/.well-known/ai-catalog.json>; rel="ai-catalog"; type="application/json"`);
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);

    // 1. Canonical bare domain 301
    if (url.hostname === `www.${CANONICAL_HOST}`) {
      url.hostname = CANONICAL_HOST;
      return Response.redirect(url.toString(), 301);
    }

    const pathname = url.pathname;

    // 2. Streamable HTTP MCP Server (/mcp) & SEP-2127 Server Card alias (/mcp/server-card)
    if (pathname === "/mcp") {
      return handleMcp(request);
    }
    if (pathname === "/mcp/server-card") {
      const cardRes = await env.ASSETS.fetch(new Request(new URL("/.well-known/mcp/server-card.json", url.origin).toString(), { method: "GET" }));
      const h = new Headers(cardRes.headers);
      h.set("Content-Type", "application/mcp-server-card+json; charset=utf-8");
      h.set("Access-Control-Allow-Origin", "*");
      h.set("Cache-Control", "public, max-age=3600");
      h.set("X-Content-Type-Options", "nosniff");
      h.set("X-Robots-Tag", "noindex");
      return new Response(request.method === "HEAD" ? null : cardRes.body, { status: cardRes.status, headers: h });
    }

    // 3. Public Read-Only Agent Lookup REST API (/api/*)
    if (pathname === "/api" || pathname.startsWith("/api/")) {
      return handleRestApi(request, url);
    }

    // 4. Search for Agents (/.well-known/search)
    if (pathname === "/.well-known/search") {
      return handleSearchForAgents(request, url);
    }

    // 5. Well-known discovery manifests & clean JSON 404 for unpublished auth/optional endpoints (never HTML fallback)
    if (pathname.startsWith("/.well-known/")) {
      if (request.method === "OPTIONS") {
        return new Response(null, {
          status: 204,
          headers: {
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Methods": "GET, HEAD, OPTIONS",
          },
        });
      }
      if (!KNOWN_WELL_KNOWN_FILES.has(pathname)) {
        return jsonResponse({ error: "not_found", path: pathname }, 404, { "Cache-Control": "no-store" });
      }
      const wkRes = await env.ASSETS.fetch(new Request(new URL(pathname, url.origin).toString(), { method: "GET" }));
      if (!wkRes.ok) {
        return jsonResponse({ error: "not_found", path: pathname }, 404, { "Cache-Control": "no-store" });
      }
      const h = new Headers(wkRes.headers);
      h.set("Content-Type", WELL_KNOWN_CONTENT_TYPES[pathname] || "application/json; charset=utf-8");
      h.set("Access-Control-Allow-Origin", "*");
      h.set("X-Content-Type-Options", "nosniff");
      h.set("X-Robots-Tag", "noindex");
      h.set("Cache-Control", "public, max-age=300");
      return new Response(request.method === "HEAD" ? null : wkRes.body, { status: 200, headers: h });
    }

    // 6. OpenAPI 3.1 spec & DNS-AID I-Lang service index
    if (pathname === "/openapi.json" || pathname === "/ai/index.ilang") {
      const res = await env.ASSETS.fetch(new Request(new URL(pathname, url.origin).toString(), { method: "GET" }));
      const h = new Headers(res.headers);
      h.set(
        "Content-Type",
        pathname.endsWith(".json") ? "application/json; charset=utf-8" : "text/plain; charset=utf-8"
      );
      h.set("Access-Control-Allow-Origin", "*");
      h.set("X-Content-Type-Options", "nosniff");
      h.set("X-Robots-Tag", "noindex");
      h.set("Cache-Control", "public, max-age=300");
      return new Response(request.method === "HEAD" ? null : res.body, { status: res.status, headers: h });
    }

    // 7. Domestic edge download mirror (/dl/*)
    if (pathname.startsWith("/dl/")) {
      return handleEdgeDownload(request, pathname, env, ctx);
    }

    // 8. One-line SSH installer (/sh, /install.sh, and /sh/install.sh)
    if (pathname === "/sh" || pathname === "/install.sh" || pathname === "/sh/install.sh") {
      const assetUrl = new URL("/install.sh", url.origin);
      const res = await env.ASSETS.fetch(new Request(assetUrl.toString(), { method: "GET" }));
      const h = new Headers(res.headers);
      h.set("Content-Type", "text/x-shellscript; charset=utf-8");
      h.set("Cache-Control", "public, max-age=300");
      h.set("X-Robots-Tag", "noindex");
      return new Response(request.method === "HEAD" ? null : res.body, { status: res.status, headers: h });
    }

    // 9. Explicit /404 and /404.html template path must return true HTTP 404 (not 307 -> 200)
    if (pathname === "/404" || pathname === "/404/" || pathname === "/404.html") {
      const errRes = await env.ASSETS.fetch(new Request(new URL("/not-found-sentinel", url.origin).toString(), { method: "GET" }));
      const h = new Headers(errRes.headers);
      h.set("Content-Type", "text/html; charset=utf-8");
      h.set("X-Robots-Tag", "noindex, follow");
      h.set("Cache-Control", "private, no-store");
      return new Response(request.method === "HEAD" ? null : errRes.body, { status: 404, headers: h });
    }

    // 10. Permanent 301 trailing-slash normalization for HTML directories
    if (SLASHLESS_HTML_DIRS.has(pathname)) {
      url.pathname = `${pathname}/`;
      return Response.redirect(url.toString(), 301);
    }

    // 11. WeChat / QQ / TIM anti-flood browser guard on HTML pages
    const ua = request.headers.get("User-Agent") || "";
    if (HTML_ROUTES.has(pathname) && isInAppChatUA(ua)) {
      return new Response(request.method === "HEAD" ? null : renderBrowserGuardHtml(url.toString()), {
        status: 200,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "private, no-store, no-transform",
          "Vary": "Accept, User-Agent",
          "X-Robots-Tag": "noindex, follow",
        },
      });
    }

    // 12. RFC 9110 Accept: text/markdown content negotiation for AI Agents
    const accept = request.headers.get("Accept") || "";
    if (HTML_ROUTES.has(pathname) && prefersMarkdown(accept)) {
      const mdPath = pathname.endsWith("/") ? `${pathname}index.md` : `${pathname}/index.md`;
      const mdRes = await env.ASSETS.fetch(new Request(new URL(mdPath, url.origin).toString(), { method: "GET" }));
      if (mdRes.ok) {
        const text = await mdRes.text();
        const estTokens = Math.max(1, Math.ceil(text.length / 4));
        const h = new Headers();
        h.set("Content-Type", "text/markdown; charset=utf-8");
        h.set("x-markdown-tokens", String(estTokens));
        h.set("Vary", "Accept, User-Agent");
        h.set("Cache-Control", "private, no-store, no-transform");
        h.set("X-Content-Type-Options", "nosniff");
        h.set("X-Robots-Tag", "noindex");
        appendAgentLinkHeaders(h, url.origin, pathname);
        return new Response(request.method === "HEAD" ? null : text, { status: 200, headers: h });
      }
    }

    // 13. Serve static assets with clean SEO, Scholar PDF headers, & Agent-Ready RFC 8288 Link headers
    const res = await env.ASSETS.fetch(request);
    const headers = new Headers(res.headers);

    if (pathname.endsWith(".pdf") && res.ok) {
      headers.set("Content-Type", "application/pdf");
      headers.set("Cache-Control", "public, max-age=86400");
    } else if (pathname.endsWith(".md")) {
      headers.set("X-Robots-Tag", "noindex, follow");
      headers.set("Content-Type", "text/markdown; charset=utf-8");
      headers.set("X-Content-Type-Options", "nosniff");
    } else if (HTML_ROUTES.has(pathname) && res.ok) {
      for (const k of ["ETag", "Content-Length", "Content-Encoding", "Last-Modified"]) {
        headers.delete(k);
      }
      headers.set("Content-Type", "text/html; charset=utf-8");
      headers.set("Cache-Control", "private, no-store, no-transform");
      headers.set("Vary", "Accept, User-Agent");
      headers.set("X-Content-Type-Options", "nosniff");
      appendAgentLinkHeaders(headers, url.origin, pathname);
      return new Response(request.method === "HEAD" ? null : res.body, { status: res.status, headers });
    } else if (res.status === 404) {
      headers.set("X-Robots-Tag", "noindex, follow");
      headers.set("Cache-Control", "private, no-store");
    }

    return new Response(request.method === "HEAD" ? null : res.body, { status: res.status, headers });
  },
};
