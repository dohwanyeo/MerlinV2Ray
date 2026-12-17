const REPO_RELEASE_BASE = "https://github.com/dohwanyeo/MerlinV2Ray/releases";
const CANONICAL_HOST = "merlinv2ray.com";
const REPORT_SLUGS = [
  "split-horizon-dns-tcp-tunnel",
  "kernel-abi-hardware-compatibility-matrix",
  "transactional-jffs-upgrade-isolation",
  "reality-tls-transparent-gateway-verification",
];

const HTML_ROUTES = new Set([
  "/",
  "/en/",
  "/ai/",
  "/en/ai/",
  "/research/",
  "/en/research/",
  ...REPORT_SLUGS.map((s) => `/research/${s}/`),
  ...REPORT_SLUGS.map((s) => `/en/research/${s}/`),
]);

const SLASHLESS_HTML_DIRS = new Set([
  "/en",
  "/ai",
  "/en/ai",
  "/research",
  "/en/research",
  ...REPORT_SLUGS.map((s) => `/research/${s}`),
  ...REPORT_SLUGS.map((s) => `/en/research/${s}`),
]);

function isInAppChatUA(ua) {
  return /(MicroMessenger|QQ\/|TIM\/)/i.test(ua || "");
}

function renderBrowserGuardHtml(targetUrl) {
  const safeUrl = String(targetUrl).replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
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

async function handleEdgeDownload(request, pathname, ctx) {
  let upstreamUrl = null;
  let ttl = 600;
  let cacheControl = "public, max-age=600";

  if (pathname === "/dl/version.json" || pathname === "/dl/latest/version.json") {
    upstreamUrl = `${REPO_RELEASE_BASE}/latest/download/version.json`;
    ttl = 300;
    cacheControl = "public, max-age=300";
  } else {
    const mLatest = pathname.match(/^\/dl\/latest\/([a-zA-Z0-9._-]+)$/);
    const mVer = pathname.match(/^\/dl\/(v[0-9]+\.[0-9]+\.[0-9]+)\/([a-zA-Z0-9._-]+)$/);
    if (mLatest) {
      upstreamUrl = `${REPO_RELEASE_BASE}/latest/download/${mLatest[1]}`;
      ttl = 600;
      cacheControl = "public, max-age=600";
    } else if (mVer) {
      upstreamUrl = `${REPO_RELEASE_BASE}/download/${mVer[1]}/${mVer[2]}`;
      ttl = 31536000;
      cacheControl = "public, max-age=31536000, immutable";
    }
  }

  if (!upstreamUrl) {
    return new Response("Not Found\n", { status: 404, headers: { "X-Robots-Tag": "noindex" } });
  }

  const cache = caches.default;
  const cacheUrl = new URL(request.url);
  cacheUrl.searchParams.set("_epoch", "1.0.2");
  const cacheKey = new Request(cacheUrl.toString(), { method: "GET" });
  let resp = await cache.match(cacheKey);
  if (!resp) {
    const upstreamResp = await fetch(upstreamUrl, {
      redirect: "follow",
      headers: { "User-Agent": "MerlinV2Ray-EdgeMirror/1.0.2" },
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

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);

    // 1. Canonical bare domain 301
    if (url.hostname === `www.${CANONICAL_HOST}`) {
      url.hostname = CANONICAL_HOST;
      return Response.redirect(url.toString(), 301);
    }

    const pathname = url.pathname;

    // 2. Domestic edge download mirror (/dl/*)
    if (pathname.startsWith("/dl/")) {
      return handleEdgeDownload(request, pathname, ctx);
    }

    // 3. One-line SSH installer (/sh and /install.sh)
    if (pathname === "/sh" || pathname === "/install.sh") {
      const assetUrl = new URL("/install.sh", url.origin);
      const res = await env.ASSETS.fetch(new Request(assetUrl.toString(), { method: "GET" }));
      const h = new Headers(res.headers);
      h.set("Content-Type", "text/x-shellscript; charset=utf-8");
      h.set("Cache-Control", "public, max-age=300");
      h.set("X-Robots-Tag", "noindex");
      return new Response(request.method === "HEAD" ? null : res.body, { status: res.status, headers: h });
    }

    // 4. Permanent 301 trailing-slash normalization for HTML directories
    if (SLASHLESS_HTML_DIRS.has(pathname)) {
      url.pathname = `${pathname}/`;
      return Response.redirect(url.toString(), 301);
    }

    // 5. WeChat / QQ / TIM anti-flood browser guard on HTML pages
    const ua = request.headers.get("User-Agent") || "";
    if (HTML_ROUTES.has(pathname) && isInAppChatUA(ua)) {
      return new Response(renderBrowserGuardHtml(url.toString()), {
        status: 200,
        headers: {
          "Content-Type": "text/html; charset=utf-8",
          "Cache-Control": "private, no-store",
          "Vary": "User-Agent",
          "X-Robots-Tag": "noindex, follow",
        },
      });
    }

    // 6. Accept: text/markdown content negotiation for AI Agents
    const accept = request.headers.get("Accept") || "";
    if (HTML_ROUTES.has(pathname) && accept.includes("text/markdown") && !accept.includes("text/html")) {
      const mdPath = pathname.endsWith("/") ? `${pathname}index.md` : `${pathname}/index.md`;
      const mdRes = await env.ASSETS.fetch(new Request(new URL(mdPath, url.origin).toString(), { method: "GET" }));
      if (mdRes.ok) {
        const text = await mdRes.text();
        const estTokens = Math.max(1, Math.ceil(text.length / 4));
        return new Response(request.method === "HEAD" ? null : text, {
          status: 200,
          headers: {
            "Content-Type": "text/markdown; charset=utf-8",
            "x-markdown-tokens": String(estTokens),
            "Vary": "Accept",
            "Cache-Control": "public, max-age=600",
            "X-Robots-Tag": "noindex",
          },
        });
      }
    }

    // 7. Serve static assets with clean SEO, Scholar PDF headers, & Agent-Ready RFC 8288 Link headers
    const res = await env.ASSETS.fetch(request);
    const headers = new Headers(res.headers);

    if (pathname.endsWith(".pdf") && res.ok) {
      headers.set("Content-Type", "application/pdf");
      headers.set("Cache-Control", "public, max-age=86400");
    } else if (pathname.endsWith(".md") || pathname.startsWith("/.well-known/")) {
      headers.set("X-Robots-Tag", "noindex");
      if (pathname.endsWith(".md")) {
        headers.set("Content-Type", "text/markdown; charset=utf-8");
      } else if (pathname.endsWith(".json")) {
        headers.set("Content-Type", "application/json; charset=utf-8");
      }
    } else if (HTML_ROUTES.has(pathname) && res.ok) {
      const mdTwin = `${url.origin}${pathname}index.md`;
      headers.append("Link", `<${mdTwin}>; rel="alternate"; type="text/markdown"`);
      headers.append("Link", `<${url.origin}/llms.txt>; rel="describedby"; type="text/plain"`);
      headers.append("Link", `<${url.origin}/.well-known/agent-skills/index.json>; rel="service-meta"; type="application/json"`);
      headers.set("Vary", "Accept, User-Agent");
    }

    return new Response(res.body, { status: res.status, headers });
  },
};
