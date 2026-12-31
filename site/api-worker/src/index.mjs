import { DurableObject } from "cloudflare:workers";

const SITE_A = ["v2ray", "now"].join(".");
const SITE_B = "merlinv2ray.com";
const ALLOWED_HOSTS = new Set([SITE_A, `www.${SITE_A}`, SITE_B, `www.${SITE_B}`]);
const ALLOWED_REPOS = new Set([
  "dohwanyeo/V2Ray",
  "dohwanyeo/MerlinV2Ray",
  "dohwanyeo/ci-sandbox-probe",
]);
const EXPECTED_BOT_APP_LOGIN = "repo-intake-helper[bot]";

const REPORT_REQUIRED_FIELDS = [
  "schema_version",
  "project",
  "version",
  "platform_or_distro",
  "arch",
  "step_code",
  "error_class",
  "error_line_normalized",
];

const SENSITIVE_PATTERNS = [
  { name: "uri_scheme", re: /\b(?:vmess|vless|ss|trojan|hysteria2?):\/\/\S+/i },
  { name: "bearer_token", re: /\bBearer\s+[A-Za-z0-9._~+/=-]{6,}/i },
  { name: "uuid", re: /\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b/ },
  { name: "ipv4", re: /\b(?:25[0-5]|2[0-4]\d|1?\d?\d)(?:\.(?:25[0-5]|2[0-4]\d|1?\d?\d)){3}\b/ },
  { name: "ipv6", re: /\b(?:[0-9a-fA-F]{1,4}:){2,}[0-9a-fA-F:]{1,}\b/ },
  { name: "http_url", re: /\bhttps?:\/\/\S+/i },
  {
    name: "domain_name",
    re: /\b(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+(?:com|net|org|io|ai|now|dev|top|xyz|cn|uk|jp|de|us|info|biz|me|sh|app|store|cloud|edu|gov)\b/i,
  },
];

const STEP_CODE_GUIDANCE = {
  EXT_TLS_443_TIMEOUT: "Verify cloud security group / VCN ingress rules allow TCP 80 & 443 and check local firewall rules.",
  CERT_ACME_80_FAIL: "Ensure TCP 80 is reachable from public validation servers and DNS A record points directly to the host.",
  NGINX_PORT_CONFLICT: "Inspect existing listeners on TCP 80/443 and stop conflicting web containers before retrying.",
  JFFS_SPACE_LOW: "Free /jffs storage so at least 15 MiB remains available before running install or upgrade.",
  PLATFORM_ABI_MISMATCH: "Match router CPU architecture and kernel generation against the 7-platform offline package table.",
  DNS_7914_TIMEOUT: "Check upstream TLS node reachability and ChinaDNS-NG 127.0.0.1:7914 health via --doctor.",
};

const FIXED_NEEDS_HUMAN_COMMENT =
  "Automated verification could not complete safely for this report. The issue has been tagged `needs-human` and queued for maintainer review. / 自动核验未能安全闭环，已标记 `needs-human` 并转交维护者人工审阅。";

const FIXED_VOID_REOPEN_COMMENT =
  "该 PR 此前已被否决作废（`void`），不支持重新开启复审；如需重新提交修复，请另开新 PR。 / This pull request was previously closed as `void` and cannot be reopened into automated review. Please open a new pull request if a fresh fix is needed.";

function fixedResolvedIssueComment(prNumber) {
  return `A verified fix for this report has been merged into \`main\` (PR #${prNumber}) and will ship in the next tagged release. / 针对该报告的修复补丁已通过核验并合入 \`main\`（PR #${prNumber}），将随下一正式标签版本发布。`;
}

let jwksCache = { url: "", expiresAt: 0, keys: [] };

function jsonResp(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
      "X-Robots-Tag": "noindex",
    },
  });
}

function toHex(buf) {
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function sha256Hex(str) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(str));
  return toHex(digest);
}

async function hmacSha256Hex(keyStr, msgStr) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(keyStr),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(msgStr));
  return toHex(sig);
}

function timingSafeEqualStr(a, b) {
  if (typeof a !== "string" || typeof b !== "string") return false;
  const enc = new TextEncoder();
  const ab = enc.encode(a);
  const bb = enc.encode(b);
  if (ab.byteLength !== bb.byteLength) return false;
  let diff = 0;
  for (let i = 0; i < ab.byteLength; i++) diff |= ab[i] ^ bb[i];
  return diff === 0;
}

function b64UrlEncodeBytes(bytes) {
  let bin = "";
  const arr = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  for (let i = 0; i < arr.length; i++) bin += String.fromCharCode(arr[i]);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function b64UrlDecodeToBytes(str) {
  const pad = "=".repeat((4 - (str.length % 4)) % 4);
  const b64 = (str + pad).replace(/-/g, "+").replace(/_/g, "/");
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function decodeBase64Utf8(b64) {
  const clean = String(b64 || "").replace(/\s+/g, "");
  const bin = atob(clean);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

function normalizeSubnet(rawIp) {
  const ip = (rawIp || "").trim();
  if (!ip) return "v4:0.0.0.0/24";
  if (ip.includes(".")) {
    const cleanV4 = ip.replace(/^::ffff:/i, "");
    const parts = cleanV4.split(".");
    if (parts.length === 4) {
      return `v4:${parts[0]}.${parts[1]}.${parts[2]}.0/24`;
    }
  }
  if (ip.includes(":")) {
    const zoneStripped = ip.split("%")[0].toLowerCase();
    const halves = zoneStripped.split("::");
    const left = halves[0] ? halves[0].split(":").filter(Boolean) : [];
    const rightParts = halves.length > 1 && halves[1] ? halves[1].split(":").filter(Boolean) : [];
    const missing = Math.max(0, 8 - (left.length + rightParts.length));
    const full = [...left, ...Array(missing).fill("0"), ...rightParts].slice(0, 8).map((h) => h.padStart(4, "0"));
    return `v6:${full[0]}:${full[1]}:${full[2]}::/48`;
  }
  return "v4:0.0.0.0/24";
}

function parseMajorMinor(ver) {
  const cleaned = String(ver || "").trim().replace(/^v/i, "");
  const m = cleaned.match(/^(\d+)\.(\d+)/);
  return m ? `${m[1]}.${m[2]}` : "0.0";
}

// R2-1: Autofix PR qualification MUST check branch prefix AND same head.repo AND Bot App 6478266 login!
export function isTrustedAutofixPullRequest(pr, repoFullName) {
  const headRef = String(pr?.head?.ref || "");
  if (!headRef.startsWith("autofix/")) return false;
  const headRepoFull = String(pr?.head?.repo?.full_name || "");
  if (!repoFullName || headRepoFull !== repoFullName) return false;
  const prAuthorLogin = String(pr?.user?.login || "");
  const prAuthorType = String(pr?.user?.type || "");
  return prAuthorLogin === EXPECTED_BOT_APP_LOGIN && prAuthorType === "Bot";
}

// R2-8: Segment-strict path normalization before allowlist & exclusion matching
const ALLOWED_AUTOFIX_DIRS = new Set(["scripts", "plugin", "sh", "site", "docs", "data", "i18n"]);

export function isAllowedAutofixPath(relPath) {
  if (typeof relPath !== "string") return false;
  if (!relPath || relPath !== relPath.trim() || relPath.includes("\\") || relPath.includes("\0")) return false;
  const segs = relPath.split("/");
  if (!segs.length) return false;
  for (const seg of segs) {
    if (!seg || seg === "." || seg === "..") return false;
  }
  const norm = segs.join("/");
  if (segs[0] === ".github" || segs[0] === "dist") return false;
  if (norm === "plugin/merlinray/res/release-pubkey.pem") return false;
  if (norm === "install.sh") return true;
  return segs.length >= 2 && ALLOWED_AUTOFIX_DIRS.has(segs[0]);
}

export function parseUnifiedDiff(diffText) {
  const lines = String(diffText || "").replace(/\r\n/g, "\n").split("\n");
  const patches = [];
  let i = 0;

  while (i < lines.length) {
    if (!lines[i].startsWith("--- ")) {
      i++;
      continue;
    }
    const oldHeader = lines[i].slice(4).trim().split("\t")[0];
    i++;
    if (i >= lines.length || !lines[i].startsWith("+++ ")) {
      throw new Error("malformed_diff_missing_plus_header");
    }
    const newHeader = lines[i].slice(4).trim().split("\t")[0];
    i++;

    if (newHeader === "/dev/null") {
      throw new Error("file_deletion_forbidden_by_hard_line");
    }
    const oldPath = oldHeader === "/dev/null" ? null : oldHeader.startsWith("a/") ? oldHeader.slice(2) : oldHeader;
    const newPath = newHeader.startsWith("b/") ? newHeader.slice(2) : newHeader;
    if (!isAllowedAutofixPath(newPath) || (oldPath !== null && !isAllowedAutofixPath(oldPath))) {
      throw new Error(`forbidden_autofix_path:${newPath}`);
    }

    const hunks = [];
    while (i < lines.length && !lines[i].startsWith("--- ") && !lines[i].startsWith("diff --git ")) {
      if (lines[i].startsWith("@@ ")) {
        const m = lines[i].match(/^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/);
        if (!m) throw new Error("malformed_hunk_header");
        const oldStart = Number(m[1]);
        const oldLines = m[2] !== undefined ? Number(m[2]) : 1;
        const newStart = Number(m[3]);
        const newLines = m[4] !== undefined ? Number(m[4]) : 1;
        i++;
        const hunkLines = [];
        while (
          i < lines.length &&
          !lines[i].startsWith("@@ ") &&
          !lines[i].startsWith("--- ") &&
          !lines[i].startsWith("diff --git ")
        ) {
          const hl = lines[i];
          if (hl.startsWith("+") || hl.startsWith("-") || hl.startsWith(" ")) {
            if (hl.startsWith("+") && /-----BEGIN [A-Z0-9 ]+-----/.test(hl)) {
              throw new Error("key_material_in_diff_forbidden");
            }
            hunkLines.push(hl);
          } else if (hl.startsWith("\\ No newline at end of file")) {
            // ignore marker
          } else if (hl === "" && i === lines.length - 1) {
            // trailing newline after split
          } else {
            break;
          }
          i++;
        }
        hunks.push({ oldStart, oldLines, newStart, newLines, lines: hunkLines });
      } else {
        i++;
      }
    }
    if (!hunks.length) throw new Error(`empty_hunks_for:${newPath}`);
    patches.push({ oldPath, newPath, isNew: oldPath === null, hunks });
  }

  if (!patches.length) throw new Error("no_file_patches_found");
  return patches;
}

export function applyFileHunks(originalText, hunks) {
  const hadTrailingNewline = originalText.endsWith("\n") || originalText === "";
  const srcLines = originalText === "" ? [] : originalText.replace(/\r\n/g, "\n").replace(/\n$/, "").split("\n");
  const out = [];
  let cursor = 0;

  for (const h of hunks) {
    const targetIdx = h.oldStart === 0 ? 0 : h.oldStart - 1;
    if (targetIdx < cursor || targetIdx > srcLines.length) {
      throw new Error(`hunk_out_of_range_at_line_${h.oldStart}`);
    }
    while (cursor < targetIdx) {
      out.push(srcLines[cursor++]);
    }
    for (const hl of h.lines) {
      const prefix = hl[0];
      const content = hl.slice(1);
      if (prefix === " " || prefix === "-") {
        if (cursor >= srcLines.length || srcLines[cursor] !== content) {
          throw new Error(`hunk_context_mismatch_at_line_${cursor + 1}`);
        }
        if (prefix === " ") out.push(content);
        cursor++;
      } else if (prefix === "+") {
        out.push(content);
      }
    }
  }
  while (cursor < srcLines.length) {
    out.push(srcLines[cursor++]);
  }
  return out.join("\n") + (hadTrailingNewline ? "\n" : "");
}

async function importPkcs8PrivateKey(pemText) {
  const b64 = String(pemText || "")
    .replace(/-----BEGIN [A-Z0-9 ]+-----/g, "")
    .replace(/-----END [A-Z0-9 ]+-----/g, "")
    .replace(/\\n/g, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const der = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) der[i] = bin.charCodeAt(i);
  return crypto.subtle.importKey(
    "pkcs8",
    der.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
}

export async function signGitHubAppJwt(appId, pkcs8Pem) {
  const now = Math.floor(Date.now() / 1000);
  const enc = new TextEncoder();
  const header = b64UrlEncodeBytes(enc.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const payload = b64UrlEncodeBytes(enc.encode(JSON.stringify({ iat: now - 60, exp: now + 540, iss: String(appId) })));
  const signingInput = `${header}.${payload}`;
  const key = await importPkcs8PrivateKey(pkcs8Pem);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, enc.encode(signingInput));
  return `${signingInput}.${b64UrlEncodeBytes(sig)}`;
}

async function getInstallationToken(env, repo, kind) {
  const ghBase = (env.MOCK_GITHUB_API_URL || "https://api.github.com").replace(/\/+$/, "");
  const appId = kind === "cto" ? env.CTO_AUDIT_APP_ID : env.BOT_APP_ID;
  const pem = kind === "cto" ? env.CTO_AUDIT_APP_PRIVATE_KEY : env.BOT_APP_PRIVATE_KEY;
  const jwt = await signGitHubAppJwt(appId, pem);
  const instRes = await fetch(`${ghBase}/repos/${repo}/installation`, {
    headers: {
      Authorization: `Bearer ${jwt}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "issue-api-worker",
      "X-GitHub-Api-Version": "2022-11-28",
    },
  });
  if (!instRes.ok) {
    throw new Error(`installation_lookup_failed_${instRes.status}`);
  }
  const instObj = await instRes.json();
  const tokRes = await fetch(`${ghBase}/app/installations/${instObj.id}/access_tokens`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${jwt}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "issue-api-worker",
      "X-GitHub-Api-Version": "2022-11-28",
    },
  });
  if (!tokRes.ok) {
    throw new Error(`installation_token_failed_${tokRes.status}`);
  }
  const tokObj = await tokRes.json();
  return { token: tokObj.token, ghBase };
}

async function ghApiCall(ghBase, token, method, path, body = undefined) {
  const res = await fetch(`${ghBase}${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      Accept: "application/vnd.github+json",
      "Content-Type": "application/json",
      "User-Agent": "issue-api-worker",
      "X-GitHub-Api-Version": "2022-11-28",
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let data = {};
  try {
    data = text ? JSON.parse(text) : {};
  } catch {
    data = { raw: text };
  }
  return { status: res.status, ok: res.ok, data };
}

async function verifyActionsOidc(request, env, allowedWorkflowNames) {
  const auth = request.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) return { ok: false, reason: "missing_bearer" };
  const token = auth.slice(7).trim();
  const parts = token.split(".");
  if (parts.length !== 3) return { ok: false, reason: "malformed_jwt" };

  let header;
  let claims;
  try {
    header = JSON.parse(new TextDecoder().decode(b64UrlDecodeToBytes(parts[0])));
    claims = JSON.parse(new TextDecoder().decode(b64UrlDecodeToBytes(parts[1])));
  } catch {
    return { ok: false, reason: "invalid_jwt_json" };
  }
  if (header.alg !== "RS256" || !header.kid) return { ok: false, reason: "unsupported_alg" };

  const nowSec = Math.floor(Date.now() / 1000);
  if (claims.iss !== "https://token.actions.githubusercontent.com") return { ok: false, reason: "bad_iss" };
  const audMatch = Array.isArray(claims.aud) ? claims.aud.includes("issue-api") : claims.aud === "issue-api";
  if (!audMatch) return { ok: false, reason: "bad_aud" };
  if (typeof claims.exp !== "number" || claims.exp <= nowSec) return { ok: false, reason: "expired" };
  if (!ALLOWED_REPOS.has(claims.repository)) return { ok: false, reason: "bad_repo" };
  if (claims.ref !== "refs/heads/main") return { ok: false, reason: "bad_ref" };

  const expectedRefs = allowedWorkflowNames.map((wf) => `${claims.repository}/.github/workflows/${wf}@refs/heads/main`);
  if (!expectedRefs.includes(claims.job_workflow_ref)) {
    return { ok: false, reason: "bad_job_workflow_ref" };
  }

  const jwksUrl = env.MOCK_OIDC_JWKS_URL || "https://token.actions.githubusercontent.com/.well-known/jwks";
  if (jwksCache.url !== jwksUrl || Date.now() > jwksCache.expiresAt) {
    const jRes = await fetch(jwksUrl, { headers: { "User-Agent": "issue-api-worker" } });
    if (!jRes.ok) return { ok: false, reason: "jwks_fetch_failed" };
    const jBody = await jRes.json();
    jwksCache = { url: jwksUrl, expiresAt: Date.now() + 600_000, keys: jBody.keys || [] };
  }
  const jwk = jwksCache.keys.find((k) => k.kid === header.kid);
  if (!jwk) return { ok: false, reason: "unknown_kid" };

  const pubKey = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const validSig = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    pubKey,
    b64UrlDecodeToBytes(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
  );
  if (!validSig) return { ok: false, reason: "bad_signature" };
  return { ok: true, claims };
}

async function writeAuditLog(env, entry) {
  try {
    await env.AUDIT_DB.prepare(
      `INSERT INTO audit_logs (audit_id, created_at, endpoint, mode, repo, issue_or_pr, status, request_json, response_json)
       VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)`,
    )
      .bind(
        entry.audit_id,
        new Date().toISOString(),
        entry.endpoint,
        entry.mode || null,
        entry.repo || null,
        entry.issue_or_pr ?? null,
        entry.status,
        entry.request_json || null,
        entry.response_json || null,
      )
      .run();
  } catch {
    // Do not crash caller if D1 audit insert encounters transient error
  }
}

// R2-11: Every 401 and 409 rejection on /api/review writes mode='review_rejected' with error & review_id
async function rejectReviewRequest(env, httpStatus, errBody, meta = {}) {
  const payload = { ...errBody, review_id: errBody.review_id ?? meta.review_id ?? null };
  await writeAuditLog(env, {
    audit_id: `rev_rej_${crypto.randomUUID().replace(/-/g, "").slice(0, 12)}`,
    endpoint: "/api/review",
    mode: "review_rejected",
    repo: meta.repo || null,
    issue_or_pr: meta.pr_number ?? null,
    status: String(errBody.error || `http_${httpStatus}`),
    request_json: JSON.stringify({
      review_id: payload.review_id,
      method: meta.method || "POST",
      action: meta.action || null,
      http_status: httpStatus,
    }),
    response_json: JSON.stringify(payload),
  });
  return jsonResp(payload, httpStatus);
}

async function enqueueEscalation(env, item) {
  const escId = `esc_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`;
  const nowIso = new Date().toISOString();
  await env.AUDIT_DB.prepare(
    `INSERT INTO escalations (escalation_id, repo, issue_or_pr, kind, summary, url, status, created_at, updated_at)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6, 'pending_feishu', ?7, ?7)`,
  )
    .bind(
      escId,
      item.repo,
      Number(item.issue_or_pr || 0),
      String(item.kind || "needs_human"),
      String(item.summary || "").slice(0, 1000),
      String(item.url || `https://github.com/${item.repo}/issues/${item.issue_or_pr || 0}`),
      nowIso,
    )
    .run();
  return escId;
}

async function tagIssueNeedsHuman(ghBase, botTok, repo, issueNumber) {
  if (!issueNumber) return;
  await ghApiCall(ghBase, botTok, "POST", `/repos/${repo}/issues/${issueNumber}/labels`, {
    labels: ["needs-human"],
  });
  await ghApiCall(ghBase, botTok, "POST", `/repos/${repo}/issues/${issueNumber}/comments`, {
    body: FIXED_NEEDS_HUMAN_COMMENT,
  });
}

async function inspectCommitCiState(env, repo, headSha, opts = {}) {
  const throwOnApiError = Boolean(opts.throwOnApiError);
  try {
    const { token: botTok, ghBase } = await getInstallationToken(env, repo, "bot");
    const crRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${repo}/commits/${headSha}/check-runs`);
    if (!crRes.ok || !Array.isArray(crRes.data?.check_runs)) {
      if (throwOnApiError) {
        throw new Error(`inspect_ci_http_${crRes.status}`);
      }
      return { ci_state: "unknown", failed_checks: [], pending_checks: [] };
    }
    const runs = crRes.data.check_runs.filter((r) => r.name !== "cto-audit");
    if (!runs.length) {
      return { ci_state: "running", failed_checks: [], pending_checks: ["awaiting_check_runs"] };
    }
    const pending = runs.filter((r) => r.status !== "completed").map((r) => r.name);
    const failed = runs
      .filter((r) => r.status === "completed" && !["success", "skipped", "neutral"].includes(r.conclusion))
      .map((r) => r.name);
    if (failed.length) return { ci_state: "failed", failed_checks: failed, pending_checks: pending };
    if (pending.length) return { ci_state: "running", failed_checks: [], pending_checks: pending };
    return { ci_state: "green", failed_checks: [], pending_checks: [] };
  } catch (err) {
    if (throwOnApiError) throw err;
    return { ci_state: "unknown", failed_checks: [], pending_checks: [] };
  }
}

async function isCtoAuditAlreadySuccess(ghBase, botTok, repo, headSha) {
  const stRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${repo}/commits/${headSha}/statuses`);
  if (!stRes.ok || !Array.isArray(stRes.data)) return false;
  const latestCto = stRes.data.find((s) => s && s.context === "cto-audit");
  return latestCto?.state === "success";
}

async function applyHermesFixToBranch(env, row, diffText) {
  if (!String(row.branch || "").startsWith("autofix/")) {
    throw new Error("fix_only_allowed_on_autofix_branch");
  }
  const patches = parseUnifiedDiff(diffText);
  const { token: botTok, ghBase } = await getInstallationToken(env, row.repo, "bot");
  const { token: ctoTok } = await getInstallationToken(env, row.repo, "cto");

  const commitRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${row.repo}/git/commits/${row.head_sha}`);
  if (!commitRes.ok || !commitRes.data?.tree?.sha) {
    throw new Error(`get_git_commit_failed_${commitRes.status}`);
  }
  const baseTreeSha = commitRes.data.tree.sha;
  const treeRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${row.repo}/git/trees/${baseTreeSha}?recursive=1`);
  const modeByPath = new Map();
  if (treeRes.ok && Array.isArray(treeRes.data?.tree)) {
    for (const item of treeRes.data.tree) {
      if (item.path && item.mode) modeByPath.set(item.path, item.mode);
    }
  }

  const newTreeEntries = [];
  for (const p of patches) {
    let originalText = "";
    if (!p.isNew) {
      const fRes = await ghApiCall(
        ghBase,
        botTok,
        "GET",
        `/repos/${row.repo}/contents/${encodeURIComponent(p.oldPath).replace(/%2F/g, "/")}?ref=${row.head_sha}`,
      );
      if (!fRes.ok || typeof fRes.data?.content !== "string") {
        throw new Error(`fetch_base_file_failed:${p.oldPath}`);
      }
      originalText = decodeBase64Utf8(fRes.data.content);
    }
    const patchedText = applyFileHunks(originalText, p.hunks);
    const blobRes = await ghApiCall(ghBase, botTok, "POST", `/repos/${row.repo}/git/blobs`, {
      content: patchedText,
      encoding: "utf-8",
    });
    if (!blobRes.ok || !blobRes.data?.sha) {
      throw new Error(`create_blob_failed:${p.newPath}`);
    }
    const fileMode = modeByPath.get(p.oldPath || p.newPath) || (p.newPath.endsWith(".sh") ? "100755" : "100644");
    newTreeEntries.push({
      path: p.newPath,
      mode: fileMode,
      type: "blob",
      sha: blobRes.data.sha,
    });
  }

  const createTreeRes = await ghApiCall(ghBase, botTok, "POST", `/repos/${row.repo}/git/trees`, {
    base_tree: baseTreeSha,
    tree: newTreeEntries,
  });
  if (!createTreeRes.ok || !createTreeRes.data?.sha) {
    throw new Error(`create_tree_failed_${createTreeRes.status}`);
  }

  const createCommitRes = await ghApiCall(ghBase, botTok, "POST", `/repos/${row.repo}/git/commits`, {
    message: `fix(autofix): apply second-tier automated refinement (round ${Number(row.fix_rounds || 0) + 1})`,
    tree: createTreeRes.data.sha,
    parents: [row.head_sha],
  });
  if (!createCommitRes.ok || !createCommitRes.data?.sha) {
    throw new Error(`create_commit_failed_${createCommitRes.status}`);
  }
  const newHeadSha = createCommitRes.data.sha;

  await env.AUDIT_DB.prepare(`UPDATE review_queue SET last_bot_fix_sha = ?1 WHERE review_id = ?2`)
    .bind(newHeadSha, row.review_id)
    .run();

  const refRes = await ghApiCall(ghBase, botTok, "PATCH", `/repos/${row.repo}/git/refs/heads/${row.branch}`, {
    sha: newHeadSha,
    force: false,
  });
  if (!refRes.ok) {
    throw new Error(`update_ref_failed_${refRes.status}`);
  }

  await ghApiCall(ghBase, ctoTok, "POST", `/repos/${row.repo}/statuses/${newHeadSha}`, {
    state: "pending",
    context: "cto-audit",
    description: "Awaiting CI & second-tier re-verification after automated refinement",
  });

  return { new_head_sha: newHeadSha, touched_files: patches.map((x) => x.newPath) };
}

function extractFirstJsonObject(raw) {
  const s = String(raw || "").trim();
  const stripped = s.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/i, "").trim();
  return JSON.parse(stripped);
}

function renderAutoReportBody(payload, fp, count, platformCount) {
  const guide = STEP_CODE_GUIDANCE[payload.step_code] || "Inspect diagnostic gates via --doctor and verify host/network prerequisites.";
  return [
    "### Automated Failure Aggregation Report",
    "",
    `- **Fingerprint**: \`${fp}\``,
    `- **Project**: \`${payload.project}\``,
    `- **Version**: \`${payload.version}\``,
    `- **Platform / Distro**: \`${payload.platform_or_distro}\` (\`${payload.arch}\`)`,
    `- **Step Code**: \`${payload.step_code}\``,
    `- **Error Class**: \`${payload.error_class}\``,
    `- **Normalized Error Code**: \`${payload.error_line_normalized}\``,
    `- **Distinct Submitter Subnets (7d)**: \`${count}\` (platforms: \`${platformCount}\`)`,
    "",
    "### Built-in Step Guidance",
    guide,
  ].join("\n");
}

async function executePassPipeline(env, row, opts = {}) {
  const skipStatusWrite = Boolean(opts.skipStatusWrite);
  const approvalDescription =
    opts.approvalDescription ||
    (row.owner_decision === "过" ? "Approved by owner decision" : "Approved by second-tier automated patch review");
  const { token: ctoTok, ghBase } = await getInstallationToken(env, row.repo, "cto");
  const { token: botTok } = await getInstallationToken(env, row.repo, "bot");

  // 1. Write cto-audit: success once on initial approval (R2-12 distinguishes owner decision vs automated Tier-2)
  if (!skipStatusWrite) {
    const stRes = await ghApiCall(ghBase, ctoTok, "POST", `/repos/${row.repo}/statuses/${row.head_sha}`, {
      state: "success",
      context: "cto-audit",
      description: approvalDescription,
    });
    if (!stRes.ok) {
      return { ok: false, stage: "write_status", detail: stRes.status };
    }
  }

  // 2. Fetch PR node_id and current draft / head state
  const prRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${row.repo}/pulls/${row.pr_number}`);
  if (!prRes.ok) {
    return { ok: false, stage: "get_pr", detail: prRes.status };
  }
  if (prRes.data.head?.sha && prRes.data.head.sha !== row.head_sha) {
    await env.AUDIT_DB.prepare(`UPDATE review_queue SET status = 'stale_sha', updated_at = ?1 WHERE review_id = ?2`)
      .bind(new Date().toISOString(), row.review_id)
      .run();
    return { ok: false, stage: "sha_changed", detail: "head_sha_changed" };
  }

  // 3. Mark Draft PR Ready for Review via GraphQL
  if (prRes.data.draft && prRes.data.node_id) {
    const gqlRes = await ghApiCall(ghBase, botTok, "POST", "/graphql", {
      query: `mutation($id: ID!) { markPullRequestReadyForReview(input: { pullRequestId: $id }) { pullRequest { isDraft } } }`,
      variables: { id: prRes.data.node_id },
    });
    if (!gqlRes.ok) {
      return { ok: false, stage: "mark_ready", detail: gqlRes.status };
    }
  }

  // 4. Attempt merge if required CI checks are green
  const mergeRes = await ghApiCall(ghBase, botTok, "PUT", `/repos/${row.repo}/pulls/${row.pr_number}/merge`, {
    sha: row.head_sha,
    merge_method: "squash",
  });
  if (mergeRes.ok && mergeRes.data.merged) {
    await env.AUDIT_DB.prepare(`UPDATE review_queue SET status = 'merged', updated_at = ?1 WHERE review_id = ?2`)
      .bind(new Date().toISOString(), row.review_id)
      .run();

    if (row.issue_number) {
      await ghApiCall(ghBase, botTok, "POST", `/repos/${row.repo}/issues/${row.issue_number}/comments`, {
        body: fixedResolvedIssueComment(row.pr_number),
      });
      await ghApiCall(ghBase, botTok, "PATCH", `/repos/${row.repo}/issues/${row.issue_number}`, {
        state: "closed",
        state_reason: "completed",
      });
    }
    return { ok: true, final_status: "merged", merge_sha: mergeRes.data.sha, closed_issue: row.issue_number || null };
  }

  await env.AUDIT_DB.prepare(`UPDATE review_queue SET status = 'approved_waiting_ci', updated_at = ?1 WHERE review_id = ?2`)
    .bind(new Date().toISOString(), row.review_id)
    .run();
  return { ok: true, final_status: "approved_waiting_ci", merge_http_status: mergeRes.status };
}

export class IssueStateDO extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec(`
      CREATE TABLE IF NOT EXISTS rate_buckets (
        subnet TEXT NOT NULL,
        window_type TEXT NOT NULL,
        window_key TEXT NOT NULL,
        hits INTEGER NOT NULL,
        PRIMARY KEY (subnet, window_type, window_key)
      );
      CREATE TABLE IF NOT EXISTS fingerprints (
        fp TEXT PRIMARY KEY,
        project TEXT NOT NULL,
        count INTEGER NOT NULL,
        first_seen TEXT NOT NULL,
        last_seen TEXT NOT NULL,
        last_seen_ms INTEGER NOT NULL,
        issue_number INTEGER,
        issue_state TEXT,
        last_gh_sync_ms INTEGER DEFAULT 0,
        recent_hits_ms_json TEXT NOT NULL,
        versions_json TEXT NOT NULL,
        platforms_json TEXT NOT NULL,
        submitters_json TEXT NOT NULL
      );
      CREATE TABLE IF NOT EXISTS daily_counters (
        counter_key TEXT PRIMARY KEY,
        hits INTEGER NOT NULL,
        extra_text TEXT
      );
    `);
  }

  async checkRateBucket(subnetHmacKey, nowMs) {
    const iso = new Date(nowMs).toISOString();
    const hourKey = iso.slice(0, 13);
    const dayKey = iso.slice(0, 10);

    const twoDaysAgoIso = new Date(nowMs - 2 * 86400_000).toISOString();
    this.sql.exec(
      `DELETE FROM rate_buckets
       WHERE subnet LIKE 'v4:%' OR subnet LIKE 'v6:%'
          OR (window_type = 'hour' AND window_key < ?1)
          OR (window_type = 'day' AND window_key < ?2)`,
      twoDaysAgoIso.slice(0, 13),
      twoDaysAgoIso.slice(0, 10),
    );

    const hRows = this.sql
      .exec(`SELECT hits FROM rate_buckets WHERE subnet = ?1 AND window_type = 'hour' AND window_key = ?2`, subnetHmacKey, hourKey)
      .toArray();
    const hHits = hRows.length ? Number(hRows[0].hits) : 0;
    if (hHits >= 20) {
      return { allowed: false, window: "hour", hits: hHits };
    }

    const dRows = this.sql
      .exec(`SELECT hits FROM rate_buckets WHERE subnet = ?1 AND window_type = 'day' AND window_key = ?2`, subnetHmacKey, dayKey)
      .toArray();
    const dHits = dRows.length ? Number(dRows[0].hits) : 0;
    if (dHits >= 100) {
      return { allowed: false, window: "day", hits: dHits };
    }

    this.sql.exec(
      `INSERT INTO rate_buckets (subnet, window_type, window_key, hits) VALUES (?1, 'hour', ?2, 1)
       ON CONFLICT(subnet, window_type, window_key) DO UPDATE SET hits = hits + 1`,
      subnetHmacKey,
      hourKey,
    );
    this.sql.exec(
      `INSERT INTO rate_buckets (subnet, window_type, window_key, hits) VALUES (?1, 'day', ?2, 1)
       ON CONFLICT(subnet, window_type, window_key) DO UPDATE SET hits = hits + 1`,
      subnetHmacKey,
      dayKey,
    );
    return { allowed: true, hour_hits: hHits + 1, day_hits: dHits + 1 };
  }

  async checkAndIncrementTriageQuota(repo, nowMs) {
    const dayKey = new Date(nowMs).toISOString().slice(0, 10);
    const cKey = `triage:${repo}:${dayKey}`;
    const rows = this.sql.exec(`SELECT hits FROM daily_counters WHERE counter_key = ?1`, cKey).toArray();
    const cur = rows.length ? Number(rows[0].hits) : 0;
    if (cur >= 300) {
      return { allowed: false, remaining: 0 };
    }
    this.sql.exec(
      `INSERT INTO daily_counters (counter_key, hits) VALUES (?1, 1)
       ON CONFLICT(counter_key) DO UPDATE SET hits = hits + 1`,
      cKey,
    );
    return { allowed: true, remaining: 299 - cur };
  }

  async recordReportFingerprint(params) {
    const { fp, project, version, platformEntry, subHash, candidateSubHashes, nowMs } = params;
    const nowIso = new Date(nowMs).toISOString();
    const dayKey = nowIso.slice(0, 10);

    const ttlCutoff = nowMs - 90 * 86400_000;
    this.sql.exec(`DELETE FROM fingerprints WHERE last_seen_ms < ?1`, ttlCutoff);

    const rows = this.sql.exec(`SELECT * FROM fingerprints WHERE fp = ?1`, fp).toArray();
    const sevenDaysCutoff = nowMs - 7 * 86400_000;
    const oneDayCutoff = nowMs - 86400_000;

    let count = 1;
    let firstSeen = nowIso;
    let issueNumber = null;
    let issueState = null;
    let lastGhSyncMs = 0;
    let versions = [version];
    let platforms = [platformEntry];
    let submitters = { [subHash]: nowMs };
    let recentHits = [nowMs];

    if (rows.length) {
      const r = rows[0];
      count = Number(r.count) + 1;
      firstSeen = r.first_seen;
      issueNumber = r.issue_number !== null ? Number(r.issue_number) : null;
      issueState = r.issue_state;
      lastGhSyncMs = Number(r.last_gh_sync_ms || 0);
      versions = Array.from(new Set([...JSON.parse(r.versions_json || "[]"), version]));
      platforms = Array.from(new Set([...JSON.parse(r.platforms_json || "[]"), platformEntry]));
      const rawSubs = JSON.parse(r.submitters_json || "{}");
      submitters = {};
      for (const [k, ts] of Object.entries(rawSubs)) {
        if (Number(ts) >= sevenDaysCutoff) submitters[k] = Number(ts);
      }
      // R2-10: Check sliding 7-day daily-HMAC candidates so the same subnet across UTC days is never counted twice!
      const cands = Array.isArray(candidateSubHashes) && candidateSubHashes.length ? candidateSubHashes : [subHash];
      const existingDailyKey = cands.find((cand) => Object.prototype.hasOwnProperty.call(submitters, cand));
      if (!existingDailyKey) {
        submitters[subHash] = nowMs;
      }
      recentHits = [...JSON.parse(r.recent_hits_ms_json || "[]").filter((ts) => Number(ts) >= oneDayCutoff), nowMs];

      this.sql.exec(
        `UPDATE fingerprints SET count = ?1, last_seen = ?2, last_seen_ms = ?3, recent_hits_ms_json = ?4,
         versions_json = ?5, platforms_json = ?6, submitters_json = ?7 WHERE fp = ?8`,
        count,
        nowIso,
        nowMs,
        JSON.stringify(recentHits),
        JSON.stringify(versions),
        JSON.stringify(platforms),
        JSON.stringify(submitters),
        fp,
      );
    } else {
      this.sql.exec(
        `INSERT INTO fingerprints (fp, project, count, first_seen, last_seen, last_seen_ms, issue_number, issue_state, last_gh_sync_ms, recent_hits_ms_json, versions_json, platforms_json, submitters_json)
         VALUES (?1, ?2, 1, ?3, ?4, ?5, NULL, NULL, 0, ?6, ?7, ?8, ?9)`,
        fp,
        project,
        firstSeen,
        nowIso,
        nowMs,
        JSON.stringify(recentHits),
        JSON.stringify(versions),
        JSON.stringify(platforms),
        JSON.stringify(submitters),
      );
    }

    const distinctSubmitters = Object.keys(submitters).length;
    let action = "recorded_only";
    let digestIssueNumber = null;

    if (issueNumber === null && distinctSubmitters >= 2) {
      const autoKey = `auto_issue:${project}:${dayKey}`;
      const cRows = this.sql.exec(`SELECT hits, extra_text FROM daily_counters WHERE counter_key = ?1`, autoKey).toArray();
      const autoCount = cRows.length ? Number(cRows[0].hits) : 0;
      digestIssueNumber = cRows.length && cRows[0].extra_text ? Number(cRows[0].extra_text) : null;

      if (autoCount < 3) {
        action = "create_individual_issue";
        this.sql.exec(
          `INSERT INTO daily_counters (counter_key, hits, extra_text) VALUES (?1, 1, NULL)
           ON CONFLICT(counter_key) DO UPDATE SET hits = hits + 1`,
          autoKey,
        );
      } else {
        action = digestIssueNumber ? "append_digest_issue" : "create_digest_issue";
      }
    } else if (issueNumber !== null) {
      if (nowMs - lastGhSyncMs >= 3600_000) {
        action = "sync_existing_issue";
      } else if (issueState === "closed" && recentHits.length > 5) {
        action = "create_recurrence_issue";
      }
    }

    return {
      count,
      distinct_submitters_7d: distinctSubmitters,
      platforms_count: platforms.length,
      issue_number: issueNumber,
      digest_issue_number: digestIssueNumber,
      recent_24h_hits: recentHits.length,
      day_key: dayKey,
      action,
    };
  }

  async bindCreatedIssue(params) {
    const { fp, project, dayKey, issueNumber, isDigest } = params;
    this.sql.exec(
      `UPDATE fingerprints SET issue_number = ?1, issue_state = 'open', last_gh_sync_ms = ?2 WHERE fp = ?3`,
      issueNumber,
      Date.now(),
      fp,
    );
    if (isDigest) {
      const autoKey = `auto_issue:${project}:${dayKey}`;
      this.sql.exec(`UPDATE daily_counters SET extra_text = ?1 WHERE counter_key = ?2`, String(issueNumber), autoKey);
    }
    return { ok: true };
  }

  async updateSyncedIssueState(fp, state, nowMs) {
    this.sql.exec(`UPDATE fingerprints SET issue_state = ?1, last_gh_sync_ms = ?2 WHERE fp = ?3`, state, nowMs, fp);
    return { ok: true };
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const hostHeader = (request.headers.get("Host") || url.hostname || "").split(":")[0].toLowerCase();
    if (!ALLOWED_HOSTS.has(hostHeader)) {
      return jsonResp({ error: "not_found" }, 404);
    }

    const path = url.pathname;

    if (path === "/api/status") {
      if (request.method !== "GET") return jsonResp({ error: "method_not_allowed" }, 405);
      const killVal = await env.KILL_KV.get("kill");
      return jsonResp({ kill: killVal === "1" }, 200);
    }

    if (path !== "/api/gh-webhook") {
      const killVal = await env.KILL_KV.get("kill");
      if (killVal === "1") {
        return jsonResp({ error: "service_paused", kill: true }, 503);
      }
    }

    const doStub = env.ISSUE_STATE.get(env.ISSUE_STATE.idFromName("global-issue-state-v1"));

    // =========================================================================
    // ROUTE 1: POST /api/report
    // =========================================================================
    if (path === "/api/report") {
      if (request.method !== "POST") return jsonResp({ error: "method_not_allowed" }, 405);

      // R2-9: Missing REPORT_HMAC_MASTER_SALT MUST fail closed with 503 (never fallback to a constant!)
      const masterSalt = String(env.REPORT_HMAC_MASTER_SALT || "").trim();
      if (!masterSalt) {
        return jsonResp({ error: "service_misconfigured", detail: "missing_report_hmac_salt" }, 503);
      }

      const allowTestHdr = env.MOCK_ALLOW_TEST_HEADERS === "1";
      const rawIp =
        (allowTestHdr && request.headers.get("X-Test-Client-IP")) ||
        request.headers.get("CF-Connecting-IP") ||
        "0.0.0.0";
      const subnet = normalizeSubnet(rawIp);
      const nowMs =
        allowTestHdr && request.headers.get("X-Test-Now-Ms")
          ? Number(request.headers.get("X-Test-Now-Ms"))
          : Date.now();

      // S-6 + R2-10: Compute today's daily-salted HMAC subnet prefix AND past 7 UTC days' candidate daily hashes in memory
      const candidateSubHashes = [];
      for (let d = 0; d <= 7; d++) {
        const dStr = new Date(nowMs - d * 86400_000).toISOString().slice(0, 10);
        if (d === 0 || !candidateSubHashes._seenDates?.has(dStr)) {
          if (!candidateSubHashes._seenDates) candidateSubHashes._seenDates = new Set();
          candidateSubHashes._seenDates.add(dStr);
          const dSalt = await hmacSha256Hex(masterSalt, dStr);
          candidateSubHashes.push((await hmacSha256Hex(dSalt, subnet)).slice(0, 16));
        }
      }
      delete candidateSubHashes._seenDates;
      const subHash = candidateSubHashes[0];

      const rateRes = await doStub.checkRateBucket(subHash, nowMs);
      if (!rateRes.allowed) {
        return jsonResp({ error: "rate_limited", window: rateRes.window }, 429);
      }

      const buf = new Uint8Array(await request.arrayBuffer());
      if (buf.byteLength > 4096) {
        return jsonResp({ error: "payload_too_large", max_bytes: 4096 }, 413);
      }

      let rawObj;
      try {
        rawObj = JSON.parse(new TextDecoder().decode(buf));
      } catch {
        return jsonResp({ error: "invalid_json" }, 400);
      }
      if (!rawObj || typeof rawObj !== "object" || Array.isArray(rawObj)) {
        return jsonResp({ error: "invalid_json_object" }, 400);
      }

      const clean = {};
      for (const f of REPORT_REQUIRED_FIELDS) {
        const val = rawObj[f];
        if (typeof val !== "string" || !val.trim() || val.length > 256) {
          return jsonResp({ error: "missing_or_invalid_field", field: f }, 400);
        }
        clean[f] = val.trim();
      }
      if (clean.project !== "v2ray" && clean.project !== "merlinv2ray") {
        return jsonResp({ error: "invalid_project" }, 400);
      }

      for (const f of REPORT_REQUIRED_FIELDS) {
        for (const pat of SENSITIVE_PATTERNS) {
          if (pat.re.test(clean[f])) {
            return jsonResp({ error: "sensitive_token_rejected", rule: pat.name }, 422);
          }
        }
      }

      const majorMinor = parseMajorMinor(clean.version);
      const fpHash = (
        await sha256Hex(`${clean.platform_or_distro}|${clean.step_code}|${clean.error_class}|${clean.error_line_normalized}`)
      ).slice(0, 16);
      const fp = `${clean.project}:${majorMinor}:${fpHash}`;

      const rec = await doStub.recordReportFingerprint({
        fp,
        project: clean.project,
        version: clean.version,
        platformEntry: `${clean.platform_or_distro}/${clean.arch}`,
        subHash,
        candidateSubHashes,
        nowMs,
      });

      const targetRepo =
        env.MOCK_REPORT_TARGET_REPO ||
        (clean.project === "v2ray" ? "dohwanyeo/V2Ray" : "dohwanyeo/MerlinV2Ray");

      let createdIssueNumber = null;
      if (
        rec.action === "create_individual_issue" ||
        rec.action === "create_digest_issue" ||
        rec.action === "append_digest_issue" ||
        rec.action === "create_recurrence_issue" ||
        rec.action === "sync_existing_issue"
      ) {
        try {
          const { token, ghBase } = await getInstallationToken(env, targetRepo, "bot");
          if (rec.action === "create_individual_issue" || rec.action === "create_recurrence_issue") {
            const prefix = rec.action === "create_recurrence_issue" ? "[Auto-Report Recurrence]" : "[Auto-Report]";
            const issRes = await ghApiCall(ghBase, token, "POST", `/repos/${targetRepo}/issues`, {
              title: `${prefix} ${clean.version} · ${clean.step_code} (${clean.error_class})`,
              body: renderAutoReportBody(clean, fp, rec.distinct_submitters_7d, rec.platforms_count),
              labels: ["auto-report"],
            });
            if (issRes.ok && issRes.data.number) {
              createdIssueNumber = issRes.data.number;
              await doStub.bindCreatedIssue({
                fp,
                project: clean.project,
                dayKey: rec.day_key,
                issueNumber: createdIssueNumber,
                isDigest: false,
              });
            }
          } else if (rec.action === "create_digest_issue") {
            const issRes = await ghApiCall(ghBase, token, "POST", `/repos/${targetRepo}/issues`, {
              title: `[Auto-Report Digest] ${rec.day_key} · ${clean.project}`,
              body: renderAutoReportBody(clean, fp, rec.distinct_submitters_7d, rec.platforms_count),
              labels: ["auto-report"],
            });
            if (issRes.ok && issRes.data.number) {
              createdIssueNumber = issRes.data.number;
              await doStub.bindCreatedIssue({
                fp,
                project: clean.project,
                dayKey: rec.day_key,
                issueNumber: createdIssueNumber,
                isDigest: true,
              });
            }
          } else if (rec.action === "append_digest_issue" && rec.digest_issue_number) {
            await ghApiCall(ghBase, token, "POST", `/repos/${targetRepo}/issues/${rec.digest_issue_number}/comments`, {
              body: renderAutoReportBody(clean, fp, rec.distinct_submitters_7d, rec.platforms_count),
            });
            createdIssueNumber = rec.digest_issue_number;
            await doStub.bindCreatedIssue({
              fp,
              project: clean.project,
              dayKey: rec.day_key,
              issueNumber: createdIssueNumber,
              isDigest: false,
            });
          } else if (rec.action === "sync_existing_issue" && rec.issue_number) {
            const gIss = await ghApiCall(ghBase, token, "GET", `/repos/${targetRepo}/issues/${rec.issue_number}`);
            if (gIss.ok && gIss.data.state) {
              await doStub.updateSyncedIssueState(fp, gIss.data.state, nowMs);
            }
          }
        } catch {
          // Never expose internal GitHub errors to anonymous report callers
        }
      }

      return jsonResp(
        {
          ok: true,
          fingerprint: fp,
          recorded_count: rec.count,
          distinct_submitters_7d: rec.distinct_submitters_7d,
          issue_created: createdIssueNumber !== null,
        },
        202,
      );
    }

    // =========================================================================
    // ROUTE 2: POST /api/triage
    // =========================================================================
    if (path === "/api/triage") {
      if (request.method !== "POST") return jsonResp({ error: "method_not_allowed" }, 405);

      let reqBody;
      try {
        reqBody = await request.json();
      } catch {
        return jsonResp({ error: "invalid_json" }, 400);
      }
      const mode = reqBody?.mode || "triage";
      const allowedWfs =
        mode === "autofix_patch"
          ? ["autofix.yml"]
          : mode === "escalate"
            ? ["reply.yml", "autofix.yml"]
            : ["reply.yml"];

      const oidc = await verifyActionsOidc(request, env, allowedWfs);
      if (!oidc.ok) {
        return jsonResp({ error: "unauthorized", reason: oidc.reason }, 401);
      }

      const repo = oidc.claims.repository;
      const auditId = `aud_${crypto.randomUUID().replace(/-/g, "").slice(0, 16)}`;

      if (mode === "escalate") {
        const escId = await enqueueEscalation(env, {
          repo,
          issue_or_pr: reqBody?.issue_number ?? reqBody?.pr_number ?? 0,
          kind: reqBody?.kind || "tier1_no_patch",
          summary: reqBody?.summary || "Tier-1 workflow requested human review",
          url: reqBody?.url || `https://github.com/${repo}/issues/${reqBody?.issue_number || 0}`,
        });
        const eOut = { schema_version: "1.0", status: "escalated", audit_id: auditId, escalation_id: escId };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode: "escalate",
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: "escalated",
          request_json: JSON.stringify(reqBody),
          response_json: JSON.stringify(eOut),
        });
        return jsonResp(eOut, 200);
      }

      const quota = await doStub.checkAndIncrementTriageQuota(repo, Date.now());
      if (!quota.allowed) {
        const qOut = { schema_version: "1.0", status: "quota", audit_id: auditId };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: "quota",
          request_json: JSON.stringify(reqBody),
          response_json: JSON.stringify(qOut),
        });
        return jsonResp(qOut, 200);
      }

      let sysPrompt = env.ENGINE_PROMPT_TRIAGE || "";
      let modelId = env.ENGINE_MODEL || "";
      let userPayloadObj = reqBody;

      if (mode === "judge") {
        sysPrompt = env.ENGINE_PROMPT_JUDGE || "";
        modelId = env.ENGINE_JUDGE_MODEL || env.ENGINE_MODEL || "";
        userPayloadObj = {
          playbook_id: reqBody.playbook_id,
          language: reqBody.language,
          slots: reqBody.slots,
          allowed_domains: reqBody.allowed_domains,
          rendered_comment: reqBody.rendered_comment,
        };
      } else if (mode === "autofix_patch") {
        sysPrompt = env.ENGINE_PROMPT_AUTOFIX || "";
      } else if (mode !== "triage") {
        return jsonResp({ error: "invalid_mode" }, 400);
      }

      const upstreamUrl = env.MOCK_ENGINE_URL || `${String(env.ENGINE_BASE_URL || "").replace(/\/+$/, "")}/chat/completions`;
      const authHeaderName = env.ENGINE_AUTH_HEADER || "Authorization";
      const timeoutMs = Number(env.MOCK_ENGINE_TIMEOUT_MS || 55_000);

      let rawContent = "";
      try {
        const upRes = await fetch(upstreamUrl, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            [authHeaderName]: `Bearer ${env.ENGINE_KEY || ""}`,
            "User-Agent": "curl/8.5.0",
          },
          body: JSON.stringify({
            model: modelId,
            temperature: 0,
            max_tokens: mode === "autofix_patch" ? 4096 : 600,
            messages: [
              { role: "system", content: sysPrompt },
              { role: "user", content: JSON.stringify(userPayloadObj) },
            ],
          }),
          signal: AbortSignal.timeout(timeoutMs),
        });
        if (!upRes.ok) {
          throw new Error("upstream_http_non_200");
        }
        const upJson = await upRes.json();
        rawContent = upJson?.choices?.[0]?.message?.content;
        if (typeof rawContent !== "string" || !rawContent.trim()) {
          throw new Error("upstream_empty_content");
        }
      } catch {
        const errOut = { schema_version: "1.0", status: "upstream_error", audit_id: auditId };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: "upstream_error",
          request_json: JSON.stringify(userPayloadObj),
          response_json: JSON.stringify(errOut),
        });
        return jsonResp(errOut, 200);
      }

      let parsed;
      try {
        parsed = extractFirstJsonObject(rawContent);
      } catch {
        const badOut = { schema_version: "1.0", status: "needs_human", audit_id: auditId };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: "needs_human_invalid_json",
          request_json: JSON.stringify(userPayloadObj),
          response_json: rawContent.slice(0, 2000),
        });
        return jsonResp(badOut, 200);
      }

      if (mode === "triage") {
        const keys = Object.keys(parsed || {}).sort();
        const validTop =
          keys.length === 3 &&
          keys[0] === "language" &&
          keys[1] === "playbook_id" &&
          keys[2] === "slots" &&
          typeof parsed.playbook_id === "string" &&
          typeof parsed.language === "string" &&
          parsed.slots !== null &&
          typeof parsed.slots === "object" &&
          !Array.isArray(parsed.slots);

        if (!validTop) {
          const nhOut = { schema_version: "1.0", status: "needs_human", audit_id: auditId };
          await writeAuditLog(env, {
            audit_id: auditId,
            endpoint: "/api/triage",
            mode,
            repo,
            issue_or_pr: reqBody?.issue_number ?? null,
            status: "needs_human_schema",
            request_json: JSON.stringify(userPayloadObj),
            response_json: JSON.stringify(parsed),
          });
          return jsonResp(nhOut, 200);
        }

        const okOut = {
          schema_version: "1.0",
          status: "ok",
          audit_id: auditId,
          result: {
            playbook_id: parsed.playbook_id,
            slots: parsed.slots,
            language: parsed.language,
          },
          quota_remaining_today: quota.remaining,
        };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: "ok",
          request_json: JSON.stringify(userPayloadObj),
          response_json: JSON.stringify(okOut),
        });
        return jsonResp(okOut, 200);
      }

      if (mode === "judge") {
        const verdict = parsed?.verdict === "pass" ? "pass" : "fail";
        const jOut = {
          schema_version: "1.0",
          status: "ok",
          audit_id: auditId,
          verdict,
          checks: typeof parsed?.checks === "object" && parsed.checks ? parsed.checks : {},
        };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: `judge_${verdict}`,
          request_json: JSON.stringify(userPayloadObj),
          response_json: JSON.stringify(jOut),
        });
        return jsonResp(jOut, 200);
      }

      if (mode === "autofix_patch") {
        const rawEdits = Array.isArray(parsed?.edits) ? parsed.edits : [];
        const safeEdits = rawEdits.filter((e) => e && isAllowedAutofixPath(e.path));
        const canFix = Boolean(parsed?.can_fix) && safeEdits.length > 0 && safeEdits.length === rawEdits.length;
        const afOut = {
          schema_version: "1.0",
          status: canFix ? "ok" : "needs_engineer",
          audit_id: auditId,
          patch: canFix ? { summary: String(parsed.summary || ""), edits: safeEdits } : null,
        };
        await writeAuditLog(env, {
          audit_id: auditId,
          endpoint: "/api/triage",
          mode,
          repo,
          issue_or_pr: reqBody?.issue_number ?? null,
          status: afOut.status,
          request_json: JSON.stringify({ repo, issue_number: reqBody?.issue_number }),
          response_json: JSON.stringify(parsed),
        });
        return jsonResp(afOut, 200);
      }

      return jsonResp({ error: "invalid_mode" }, 400);
    }

    // =========================================================================
    // ROUTE 3: GET & POST /api/review (@HERMES Tier-2 pass / fix / fail & Feishu Loop)
    // =========================================================================
    if (path === "/api/review") {
      const auth = request.headers.get("Authorization") || "";
      const expected = `Bearer ${env.HERMES_REVIEW_BEARER || ""}`;
      if (!env.HERMES_REVIEW_BEARER || !timingSafeEqualStr(auth, expected)) {
        let peekReviewId = url.searchParams.get("review_id") || null;
        if (request.method === "POST") {
          try {
            const b = await request.clone().json();
            if (b && typeof b.review_id === "string") peekReviewId = b.review_id.trim() || peekReviewId;
          } catch {
            // ignore non-json unauthorized payload
          }
        }
        return rejectReviewRequest(env, 401, { error: "unauthorized", review_id: peekReviewId }, {
          review_id: peekReviewId,
          method: request.method,
        });
      }

      if (request.method === "GET") {
        const action = url.searchParams.get("action") || "poll";
        if (action === "weekly_stats") {
          const sinceIso = new Date(Date.now() - 7 * 86400_000).toISOString();
          const aRows = await env.AUDIT_DB.prepare(
            `SELECT mode, status, COUNT(*) AS cnt FROM audit_logs WHERE created_at >= ?1 GROUP BY mode, status`,
          )
            .bind(sinceIso)
            .all();
          const rRows = await env.AUDIT_DB.prepare(
            `SELECT status, hermes_verdict, owner_decision, COUNT(*) AS cnt FROM review_queue WHERE created_at >= ?1 GROUP BY status, hermes_verdict, owner_decision`,
          )
            .bind(sinceIso)
            .all();
          const eRows = await env.AUDIT_DB.prepare(
            `SELECT kind, status, COUNT(*) AS cnt FROM escalations WHERE created_at >= ?1 GROUP BY kind, status`,
          )
            .bind(sinceIso)
            .all();
          return jsonResp(
            {
              ok: true,
              since: sinceIso,
              audit_breakdown: aRows.results || [],
              review_breakdown: rRows.results || [],
              escalation_breakdown: eRows.results || [],
            },
            200,
          );
        }

        const statusFilter = url.searchParams.get("status") || "pending";
        if (statusFilter === "awaiting_owner") {
          const q = await env.AUDIT_DB.prepare(
            `SELECT * FROM review_queue WHERE status = 'awaiting_owner' ORDER BY created_at ASC LIMIT 25`,
          ).all();
          // R2-7: awaiting_owner query ALSO enriches ci_state so Feishu cards & checks know live CI state
          const enrichedAw = [];
          for (const item of q.results || []) {
            const ci = await inspectCommitCiState(env, item.repo, item.head_sha);
            enrichedAw.push({ ...item, ...ci });
          }
          return jsonResp({ ok: true, items: enrichedAw }, 200);
        }

        const q = await env.AUDIT_DB.prepare(
          `SELECT * FROM review_queue WHERE status IN ('pending_hermes', 'approved_waiting_ci') ORDER BY created_at ASC LIMIT 25`,
        ).all();
        const enriched = [];
        for (const item of q.results || []) {
          const ci = await inspectCommitCiState(env, item.repo, item.head_sha);
          enriched.push({ ...item, ...ci });
        }
        const eq = await env.AUDIT_DB.prepare(
          `SELECT * FROM escalations WHERE status = 'pending_feishu' ORDER BY created_at ASC LIMIT 25`,
        ).all();
        return jsonResp({ ok: true, items: enriched, escalations: eq.results || [] }, 200);
      }

      if (request.method === "POST") {
        let body;
        try {
          body = await request.json();
        } catch {
          return jsonResp({ error: "invalid_json" }, 400);
        }

        if (body?.action === "ack_escalation") {
          const escId = String(body.escalation_id || "").trim();
          if (!escId) return jsonResp({ error: "missing_escalation_id" }, 400);
          await env.AUDIT_DB.prepare(`UPDATE escalations SET status = 'pushed_feishu', updated_at = ?1 WHERE escalation_id = ?2`)
            .bind(new Date().toISOString(), escId)
            .run();
          return jsonResp({ ok: true, escalation_id: escId, status: "pushed_feishu" }, 200);
        }

        const reviewId = String(body?.review_id || "").trim();
        if (!reviewId) return jsonResp({ error: "missing_review_id" }, 400);

        const row = await env.AUDIT_DB.prepare(`SELECT * FROM review_queue WHERE review_id = ?1`).bind(reviewId).first();
        if (!row) return jsonResp({ error: "review_not_found" }, 404);
        if (body.head_sha && body.head_sha !== row.head_sha) {
          return rejectReviewRequest(
            env,
            409,
            { error: "head_sha_mismatch", review_id: reviewId, current_head_sha: row.head_sha },
            { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: body.action || body.verdict || "head_sha" },
          );
        }

        // CI red twice escalation -> R2-2: ONLY allowed for pending_hermes or approved_waiting_ci!
        if (body.action === "ci_red_twice") {
          if (row.status !== "pending_hermes" && row.status !== "approved_waiting_ci") {
            return rejectReviewRequest(
              env,
              409,
              { error: "ci_red_twice_not_allowed", review_id: reviewId, current_status: row.status },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "ci_red_twice" },
            );
          }
          const updCiRed = await env.AUDIT_DB.prepare(
            `UPDATE review_queue SET status = 'ci_red_escalated', ci_fail_count = ci_fail_count + 1, updated_at = ?1
             WHERE review_id = ?2 AND status IN ('pending_hermes', 'approved_waiting_ci')`,
          )
            .bind(new Date().toISOString(), reviewId)
            .run();
          if (!updCiRed?.meta?.changes) {
            return rejectReviewRequest(
              env,
              409,
              { error: "ci_red_twice_state_conflict", review_id: reviewId },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "ci_red_twice" },
            );
          }
          const { token: botTok, ghBase } = await getInstallationToken(env, row.repo, "bot");
          await tagIssueNeedsHuman(ghBase, botTok, row.repo, row.issue_number || row.pr_number);
          await writeAuditLog(env, {
            audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
            endpoint: "/api/review",
            mode: "ci_red_twice",
            repo: row.repo,
            issue_or_pr: row.pr_number,
            status: "ci_red_escalated",
            request_json: JSON.stringify({ review_id: reviewId }),
            response_json: JSON.stringify({ status: "ci_red_escalated" }),
          });
          return jsonResp({ ok: true, final_status: "ci_red_escalated" }, 200);
        }

        if (body.action === "retry_merge") {
          if (row.status !== "approved_waiting_ci") {
            return rejectReviewRequest(
              env,
              409,
              { error: "retry_merge_not_allowed", review_id: reviewId, current_status: row.status },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "retry_merge" },
            );
          }
          const ciCheck = await inspectCommitCiState(env, row.repo, row.head_sha);
          if (ciCheck.ci_state !== "green") {
            return rejectReviewRequest(
              env,
              409,
              {
                error: "ci_not_green",
                review_id: reviewId,
                ci_state: ciCheck.ci_state,
                pending_checks: ciCheck.pending_checks,
                failed_checks: ciCheck.failed_checks,
              },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "retry_merge" },
            );
          }
          const { token: botTok, ghBase } = await getInstallationToken(env, row.repo, "bot");
          const prRes = await ghApiCall(ghBase, botTok, "GET", `/repos/${row.repo}/pulls/${row.pr_number}`);
          const mState = prRes.ok ? String(prRes.data?.mergeable_state || "").toLowerCase() : "unknown";
          const curRetries = Number(row.merge_retry_count || 0);

          const escalateBlockedMerge = async (retryCnt, stateLabel) => {
            await tagIssueNeedsHuman(ghBase, botTok, row.repo, row.issue_number || row.pr_number);
            const escId = await enqueueEscalation(env, {
              repo: row.repo,
              issue_or_pr: row.pr_number,
              kind: "merge_blocked_or_retry_cap",
              summary: `PR #${row.pr_number} 无法自动合并 (mergeable_state=${stateLabel}, retries=${retryCnt})`,
              url: row.pr_html_url,
            });
            await env.AUDIT_DB.prepare(
              `UPDATE review_queue SET status = 'merge_blocked_escalated', merge_retry_count = ?1, updated_at = ?2 WHERE review_id = ?3`,
            )
              .bind(retryCnt, new Date().toISOString(), reviewId)
              .run();
            await writeAuditLog(env, {
              audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
              endpoint: "/api/review",
              mode: "retry_merge_escalated",
              repo: row.repo,
              issue_or_pr: row.pr_number,
              status: "merge_blocked_escalated",
              request_json: JSON.stringify({ review_id: reviewId, mergeable_state: stateLabel, retries: retryCnt }),
              response_json: JSON.stringify({ escalation_id: escId }),
            });
            return jsonResp(
              {
                ok: true,
                final_status: "merge_blocked_escalated",
                mergeable_state: stateLabel,
                merge_retry_count: retryCnt,
                escalation_id: escId,
              },
              200,
            );
          };

          if (mState === "dirty" || mState === "blocked" || curRetries >= 5) {
            return escalateBlockedMerge(curRetries, mState || "unknown");
          }

          const alreadySuccess = await isCtoAuditAlreadySuccess(ghBase, botTok, row.repo, row.head_sha);
          const nextRetries = curRetries + 1;
          await env.AUDIT_DB.prepare(`UPDATE review_queue SET merge_retry_count = ?1, updated_at = ?2 WHERE review_id = ?3`)
            .bind(nextRetries, new Date().toISOString(), reviewId)
            .run();

          const res = await executePassPipeline(
            env,
            { ...row, merge_retry_count: nextRetries },
            {
              skipStatusWrite: alreadySuccess,
              approvalDescription:
                row.owner_decision === "过" ? "Approved by owner decision" : "Approved by second-tier automated patch review",
            },
          );
          if (res.final_status === "approved_waiting_ci" && nextRetries >= 5) {
            return escalateBlockedMerge(nextRetries, mState || "retry_cap_5");
          }
          return jsonResp({ ...res, merge_retry_count: nextRetries }, 200);
        }

        // @OWNER Tier-3 decision from Feishu ("过" or "不过") — P0-c + R2-6 + R2-7 + R2-11 + R2-12
        if (body.owner_decision) {
          const dec = String(body.owner_decision).trim();
          if (dec !== "过" && dec !== "不过") {
            return jsonResp({ error: "invalid_owner_decision" }, 400);
          }
          if (row.status !== "awaiting_owner" || (row.owner_decision && String(row.owner_decision).trim() !== "")) {
            return rejectReviewRequest(
              env,
              409,
              {
                error: "owner_decision_not_allowed",
                review_id: reviewId,
                current_status: row.status,
                already_decided: Boolean(row.owner_decision && String(row.owner_decision).trim() !== ""),
              },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: `owner_decision:${dec}` },
            );
          }
          const claimRes = await env.AUDIT_DB.prepare(
            `UPDATE review_queue SET owner_decision = ?1, updated_at = ?2
             WHERE review_id = ?3 AND status = 'awaiting_owner' AND (owner_decision IS NULL OR owner_decision = '')`,
          )
            .bind(dec, new Date().toISOString(), reviewId)
            .run();
          if (!claimRes?.meta?.changes) {
            return rejectReviewRequest(
              env,
              409,
              { error: "owner_decision_conflict", review_id: reviewId },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: `owner_decision:${dec}` },
            );
          }

          // R2-6: Wrap all GitHub execution in try/catch; if any step fails, roll back owner_decision=NULL (keeping status='awaiting_owner'), log audit_logs, and queue Feishu retry alert!
          try {
            if (dec === "过") {
              // R2-7: Owner "过" MUST inspect CI state first; if non-green, transition to approved_waiting_ci without writing cto-audit=success or merging!
              const ci = await inspectCommitCiState(env, row.repo, row.head_sha, { throwOnApiError: true });
              if (ci.ci_state !== "green") {
                await env.AUDIT_DB.prepare(
                  `UPDATE review_queue SET status = 'approved_waiting_ci', updated_at = ?1 WHERE review_id = ?2`,
                )
                  .bind(new Date().toISOString(), reviewId)
                  .run();
                const waitOut = {
                  ok: true,
                  owner_decision: dec,
                  final_status: "approved_waiting_ci",
                  ci_state: ci.ci_state,
                  pending_checks: ci.pending_checks,
                  failed_checks: ci.failed_checks,
                };
                await writeAuditLog(env, {
                  audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
                  endpoint: "/api/review",
                  mode: "owner_approve",
                  repo: row.repo,
                  issue_or_pr: row.pr_number,
                  status: "approved_waiting_ci",
                  request_json: JSON.stringify({ review_id: reviewId, owner_decision: dec }),
                  response_json: JSON.stringify(waitOut),
                });
                return jsonResp(waitOut, 200);
              }

              // R2-12: Distinguish owner approval description from automated Tier-2 approval
              const res = await executePassPipeline(
                env,
                { ...row, owner_decision: dec },
                { approvalDescription: "Approved by owner decision" },
              );
              if (!res.ok && res.stage !== "sha_changed") {
                throw new Error(`owner_approve_gh_failed_${res.stage}_${res.detail}`);
              }
              await writeAuditLog(env, {
                audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
                endpoint: "/api/review",
                mode: "owner_approve",
                repo: row.repo,
                issue_or_pr: row.pr_number,
                status: res.final_status || (res.ok ? "approved" : res.stage),
                request_json: JSON.stringify({ review_id: reviewId, owner_decision: dec }),
                response_json: JSON.stringify(res),
              });
              return jsonResp({ ok: res.ok, owner_decision: dec, ...res }, res.ok ? 200 : 409);
            }

            // "不过" -> close PR + apply void label + write cto-audit failure (zero deletion!)
            const { token: botTok, ghBase } = await getInstallationToken(env, row.repo, "bot");
            const { token: ctoTok } = await getInstallationToken(env, row.repo, "cto");
            const lblRes = await ghApiCall(ghBase, botTok, "POST", `/repos/${row.repo}/issues/${row.pr_number}/labels`, {
              labels: ["void"],
            });
            if (!lblRes.ok) throw new Error(`void_label_failed_${lblRes.status}`);
            const clsRes = await ghApiCall(ghBase, botTok, "PATCH", `/repos/${row.repo}/pulls/${row.pr_number}`, {
              state: "closed",
            });
            if (!clsRes.ok) throw new Error(`void_close_failed_${clsRes.status}`);
            const stFailRes = await ghApiCall(ghBase, ctoTok, "POST", `/repos/${row.repo}/statuses/${row.head_sha}`, {
              state: "failure",
              context: "cto-audit",
              description: "Marked void by maintainer review",
            });
            if (!stFailRes.ok) throw new Error(`void_status_failed_${stFailRes.status}`);

            await env.AUDIT_DB.prepare(`UPDATE review_queue SET status = 'voided', updated_at = ?1 WHERE review_id = ?2`)
              .bind(new Date().toISOString(), reviewId)
              .run();
            await writeAuditLog(env, {
              audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
              endpoint: "/api/review",
              mode: "owner_void",
              repo: row.repo,
              issue_or_pr: row.pr_number,
              status: "voided",
              request_json: JSON.stringify({ review_id: reviewId, owner_decision: dec }),
              response_json: JSON.stringify({ status: "voided" }),
            });
            return jsonResp({ ok: true, owner_decision: dec, final_status: "voided" }, 200);
          } catch (err) {
            await env.AUDIT_DB.prepare(
              `UPDATE review_queue SET owner_decision = NULL, updated_at = ?1 WHERE review_id = ?2 AND status = 'awaiting_owner'`,
            )
              .bind(new Date().toISOString(), reviewId)
              .run();
            const errMsg = String(err?.message || err);
            const escId = await enqueueEscalation(env, {
              repo: row.repo,
              issue_or_pr: row.pr_number,
              kind: "owner_decision_exec_failed",
              summary: `PR #${row.pr_number} 拍板“${dec}”执行失败，请重发`,
              url: row.pr_html_url,
            });
            await writeAuditLog(env, {
              audit_id: `rev_err_${crypto.randomUUID().replace(/-/g, "").slice(0, 12)}`,
              endpoint: "/api/review",
              mode: "owner_decision_rollback",
              repo: row.repo,
              issue_or_pr: row.pr_number,
              status: "exec_failed_rolled_back",
              request_json: JSON.stringify({ review_id: reviewId, owner_decision: dec }),
              response_json: JSON.stringify({ error: errMsg, escalation_id: escId }),
            });
            return jsonResp(
              {
                ok: false,
                error: "owner_decision_exec_failed",
                review_id: reviewId,
                detail: "执行失败，请重发",
                escalation_id: escId,
              },
              502,
            );
          }
        }

        // @HERMES Tier-2 verdict: "pass" | "fix" | "fail"
        const verdict = String(body?.verdict || "").trim();
        const reason = String(body?.reason || "").trim().slice(0, 4000);
        if (!["pass", "fix", "fail"].includes(verdict)) {
          return jsonResp({ error: "invalid_verdict" }, 400);
        }

        // R2-2: verdict ('pass', 'fix', 'fail') ONLY accepts rows with status === 'pending_hermes'!
        if (row.status !== "pending_hermes") {
          return rejectReviewRequest(
            env,
            409,
            {
              error: "verdict_not_allowed_for_status",
              review_id: reviewId,
              current_status: row.status,
              verdict,
            },
            { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: `verdict:${verdict}` },
          );
        }

        // 1) PASS — P1-b: Worker independently verifies CI is green on head_sha before accepting pass!
        if (verdict === "pass") {
          const ciCheck = await inspectCommitCiState(env, row.repo, row.head_sha);
          if (ciCheck.ci_state !== "green") {
            return rejectReviewRequest(
              env,
              409,
              {
                error: "ci_not_green",
                review_id: reviewId,
                ci_state: ciCheck.ci_state,
                pending_checks: ciCheck.pending_checks,
                failed_checks: ciCheck.failed_checks,
              },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "verdict:pass" },
            );
          }
          const claimPass = await env.AUDIT_DB.prepare(
            `UPDATE review_queue SET hermes_verdict = 'pass', hermes_reason = ?1, updated_at = ?2
             WHERE review_id = ?3 AND status = 'pending_hermes'`,
          )
            .bind(reason, new Date().toISOString(), reviewId)
            .run();
          if (!claimPass?.meta?.changes) {
            return rejectReviewRequest(
              env,
              409,
              { error: "verdict_state_conflict", review_id: reviewId },
              { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: "verdict:pass" },
            );
          }
          const res = await executePassPipeline(env, row, {
            approvalDescription: "Approved by second-tier automated patch review",
          });
          await writeAuditLog(env, {
            audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
            endpoint: "/api/review",
            mode: "hermes_pass",
            repo: row.repo,
            issue_or_pr: row.pr_number,
            status: res.final_status || "approved",
            request_json: JSON.stringify({ review_id: reviewId, verdict, fix_rounds: row.fix_rounds }),
            response_json: JSON.stringify(res),
          });
          return jsonResp({ ok: true, verdict: "pass", ...res }, 200);
        }

        // 2) FIX (max 1 automated fix round -> Round 2 re-review)
        const curFixRounds = Number(row.fix_rounds || 0);
        if (verdict === "fix" && curFixRounds < 1) {
          const diffText = String(body?.diff || "");
          if (!diffText.trim()) {
            return jsonResp({ error: "missing_diff_for_fix" }, 400);
          }
          let fixRes;
          try {
            fixRes = await applyHermesFixToBranch(env, row, diffText);
          } catch (e) {
            return jsonResp({ error: "fix_apply_rejected", detail: String(e?.message || e) }, 422);
          }
          const nextRound = curFixRounds + 1;
          await env.AUDIT_DB.prepare(
            `UPDATE review_queue
             SET head_sha = ?1, fix_rounds = ?2, status = 'pending_hermes', hermes_verdict = 'fix', hermes_reason = ?3, updated_at = ?4
             WHERE review_id = ?5 AND status = 'pending_hermes'`,
          )
            .bind(fixRes.new_head_sha, nextRound, reason, new Date().toISOString(), reviewId)
            .run();
          await writeAuditLog(env, {
            audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
            endpoint: "/api/review",
            mode: "hermes_fix_committed",
            repo: row.repo,
            issue_or_pr: row.pr_number,
            status: "pending_hermes_round_2",
            request_json: JSON.stringify({ review_id: reviewId, verdict: "fix", touched_files: fixRes.touched_files }),
            response_json: JSON.stringify(fixRes),
          });
          return jsonResp(
            {
              ok: true,
              verdict: "fix",
              final_status: "pending_hermes",
              fix_rounds: nextRound,
              new_head_sha: fixRes.new_head_sha,
              touched_files: fixRes.touched_files,
            },
            200,
          );
        }

        // 3) FAIL (or Round 2 still requesting fix -> escalate to @OWNER on Feishu + mark Issue needs-human!)
        const escalationMode = verdict === "fix" ? "hermes_two_rounds_exhausted" : "hermes_fail_escalated";
        const claimFail = await env.AUDIT_DB.prepare(
          `UPDATE review_queue SET status = 'awaiting_owner', hermes_verdict = ?1, hermes_reason = ?2, updated_at = ?3
           WHERE review_id = ?4 AND status = 'pending_hermes'`,
        )
          .bind(verdict, reason, new Date().toISOString(), reviewId)
          .run();
        if (!claimFail?.meta?.changes) {
          return rejectReviewRequest(
            env,
            409,
            { error: "verdict_state_conflict", review_id: reviewId },
            { review_id: reviewId, repo: row.repo, pr_number: row.pr_number, action: `verdict:${verdict}` },
          );
        }
        try {
          const { token: botTok, ghBase } = await getInstallationToken(env, row.repo, "bot");
          await tagIssueNeedsHuman(ghBase, botTok, row.repo, row.issue_number);
        } catch {
          // best-effort GitHub label on linked issue
        }
        await writeAuditLog(env, {
          audit_id: `rev_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
          endpoint: "/api/review",
          mode: escalationMode,
          repo: row.repo,
          issue_or_pr: row.pr_number,
          status: "awaiting_owner",
          request_json: JSON.stringify({ review_id: reviewId, verdict, fix_rounds: curFixRounds, reason }),
          response_json: JSON.stringify({ status: "awaiting_owner", escalate_to_owner: true }),
        });
        return jsonResp(
          {
            ok: true,
            verdict,
            final_status: "awaiting_owner",
            escalate_to_owner: true,
            review_id: reviewId,
          },
          200,
        );
      }

      return jsonResp({ error: "method_not_allowed" }, 405);
    }

    // =========================================================================
    // ROUTE 4: POST /api/gh-webhook (cto-audit App Pull Request Webhook)
    // =========================================================================
    if (path === "/api/gh-webhook") {
      if (request.method !== "POST") return jsonResp({ error: "method_not_allowed" }, 405);

      const sigHeader = request.headers.get("X-Hub-Signature-256") || "";
      const rawText = await request.text();
      if (!env.CTO_AUDIT_WEBHOOK_SECRET || !sigHeader.startsWith("sha256=")) {
        return jsonResp({ error: "unauthorized" }, 401);
      }
      const expectedHex = await hmacSha256Hex(env.CTO_AUDIT_WEBHOOK_SECRET, rawText);
      if (!timingSafeEqualStr(sigHeader, `sha256=${expectedHex}`)) {
        return jsonResp({ error: "invalid_signature" }, 401);
      }

      const ghEvent = request.headers.get("X-GitHub-Event") || "";
      if (ghEvent === "ping") {
        return jsonResp({ ok: true, pong: true }, 200);
      }
      if (ghEvent !== "pull_request") {
        return jsonResp({ ok: true, ignored_event: ghEvent }, 200);
      }

      let payload;
      try {
        payload = JSON.parse(rawText);
      } catch {
        return jsonResp({ error: "invalid_json" }, 400);
      }

      const action = payload.action;
      if (!["opened", "synchronize", "reopened"].includes(action)) {
        return jsonResp({ ok: true, ignored_action: action }, 200);
      }

      const repo = payload.repository?.full_name || "";
      const pr = payload.pull_request;
      if (!ALLOWED_REPOS.has(repo) || !pr?.head?.sha) {
        return jsonResp({ error: "unsupported_repo" }, 400);
      }

      const headRef = String(pr.head.ref || "");
      const headSha = String(pr.head.sha);
      // R2-1: Must match autofix/* AND same head.repo.full_name AND Bot App 6478266 login!
      const isAutofix = isTrustedAutofixPullRequest(pr, repo);

      const { token: ctoTok, ghBase } = await getInstallationToken(env, repo, "cto");
      let targetState = "success";
      let reviewId = null;

      if (!isAutofix) {
        await ghApiCall(ghBase, ctoTok, "POST", `/repos/${repo}/statuses/${headSha}`, {
          state: "success",
          context: "cto-audit",
          description: "Non-autofix pull request auto-cleared",
        });
      } else {
        reviewId = `rv_${repo.split("/")[1].toLowerCase()}_${pr.number}`;
        const mIss = headRef.match(/^autofix\/issue-(\d+)/);
        const issNum = mIss ? Number(mIss[1]) : null;
        const nowIso = new Date().toISOString();
        const prHtmlUrl = String(pr.html_url || `https://github.com/${repo}/pull/${pr.number}`);
        const diffUrl = String(pr.diff_url || `https://github.com/${repo}/pull/${pr.number}.diff`);

        // R2-4 + R2-5 + S-4: Single atomic INSERT ... ON CONFLICT(repo, pr_number) DO UPDATE (never throws 500 on concurrent opened/synchronize; voided never resurrects on reopened!)
        await env.AUDIT_DB.prepare(
          `INSERT INTO review_queue (
             review_id, repo, pr_number, issue_number, head_sha, branch, pr_html_url, diff_url,
             status, fix_rounds, ci_fail_count, merge_retry_count, created_at, updated_at
           )
           VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, 'pending_hermes', 0, 0, 0, ?9, ?9)
           ON CONFLICT(repo, pr_number) DO UPDATE SET
             head_sha = CASE
               WHEN review_queue.status IN ('merged', 'voided') OR ?10 = 'opened' THEN review_queue.head_sha
               ELSE excluded.head_sha
             END,
             branch = CASE
               WHEN review_queue.status IN ('merged', 'voided') OR ?10 = 'opened' THEN review_queue.branch
               ELSE excluded.branch
             END,
             status = CASE
               WHEN review_queue.status IN ('merged', 'voided') THEN review_queue.status
               WHEN ?10 = 'synchronize' AND review_queue.last_bot_fix_sha IS NOT NULL AND review_queue.last_bot_fix_sha = excluded.head_sha THEN review_queue.status
               WHEN ?10 IN ('synchronize', 'reopened') THEN 'pending_hermes'
               ELSE review_queue.status
             END,
             hermes_verdict = CASE
               WHEN review_queue.status IN ('merged', 'voided') THEN review_queue.hermes_verdict
               WHEN ?10 = 'synchronize' AND review_queue.last_bot_fix_sha IS NOT NULL AND review_queue.last_bot_fix_sha = excluded.head_sha THEN review_queue.hermes_verdict
               WHEN ?10 IN ('synchronize', 'reopened') THEN NULL
               ELSE review_queue.hermes_verdict
             END,
             owner_decision = CASE
               WHEN review_queue.status IN ('merged', 'voided') THEN review_queue.owner_decision
               WHEN ?10 = 'synchronize' AND review_queue.last_bot_fix_sha IS NOT NULL AND review_queue.last_bot_fix_sha = excluded.head_sha THEN review_queue.owner_decision
               WHEN ?10 IN ('synchronize', 'reopened') THEN NULL
               ELSE review_queue.owner_decision
             END,
             merge_retry_count = CASE
               WHEN review_queue.status IN ('merged', 'voided') THEN review_queue.merge_retry_count
               WHEN ?10 = 'synchronize' AND review_queue.last_bot_fix_sha IS NOT NULL AND review_queue.last_bot_fix_sha = excluded.head_sha THEN review_queue.merge_retry_count
               WHEN ?10 IN ('synchronize', 'reopened') THEN 0
               ELSE review_queue.merge_retry_count
             END,
             updated_at = excluded.updated_at`,
        )
          .bind(reviewId, repo, Number(pr.number), issNum, headSha, headRef, prHtmlUrl, diffUrl, nowIso, action)
          .run();

        const curRow = await env.AUDIT_DB.prepare(`SELECT status, review_id FROM review_queue WHERE repo = ?1 AND pr_number = ?2`)
          .bind(repo, Number(pr.number))
          .first();
        reviewId = curRow?.review_id || reviewId;

        if (curRow?.status === "voided") {
          // R2-5: voided stays voided permanently; rewrite cto-audit=failure and post fixed rejection comment on reopened
          targetState = "failure";
          await ghApiCall(ghBase, ctoTok, "POST", `/repos/${repo}/statuses/${headSha}`, {
            state: "failure",
            context: "cto-audit",
            description: "Marked void previously; open a new PR for re-review",
          });
          if (action === "reopened") {
            const { token: botTok } = await getInstallationToken(env, repo, "bot");
            await ghApiCall(ghBase, botTok, "POST", `/repos/${repo}/issues/${pr.number}/comments`, {
              body: FIXED_VOID_REOPEN_COMMENT,
            });
          }
        } else if (curRow?.status === "merged") {
          targetState = "success";
        } else {
          targetState = "pending";
          await ghApiCall(ghBase, ctoTok, "POST", `/repos/${repo}/statuses/${headSha}`, {
            state: "pending",
            context: "cto-audit",
            description: "Awaiting automated second-tier patch review",
          });
        }
      }

      await writeAuditLog(env, {
        audit_id: `wh_${crypto.randomUUID().replace(/-/g, "").slice(0, 14)}`,
        endpoint: "/api/gh-webhook",
        mode: action,
        repo,
        issue_or_pr: Number(pr.number),
        status: `cto_audit_${targetState}`,
        request_json: JSON.stringify({
          action,
          branch: headRef,
          head_sha: headSha,
          head_repo: pr?.head?.repo?.full_name || null,
          user: pr?.user?.login || null,
          trusted_autofix: isAutofix,
        }),
        response_json: JSON.stringify({ state: targetState, review_id: reviewId }),
      });

      return jsonResp({ ok: true, cto_audit_state: targetState, review_id: reviewId }, 200);
    }

    return jsonResp({ error: "not_found" }, 404);
  },
};
