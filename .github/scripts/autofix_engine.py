#!/usr/bin/env python3
"""Tier-1 Autofix Engine: calls issue-api (/api/triage mode=autofix_patch) via OIDC and opens Draft PRs."""
from __future__ import annotations
import base64
import json
import os
import pathlib
import re
import subprocess
import tempfile
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
API_TRIAGE_URL = "https://merlinv2ray.com/api/triage"
ALLOWED_TOP_PREFIXES = ("scripts/", "plugin/", "sh/", "site/", "docs/", "data/", "i18n/")
FORBIDDEN_PUNCT = ("\u2014", "\u2013", "\u300c", "\u300d")

CREDENTIAL_PATTERNS = [
    re.compile(r"\b(?:vmess|vless|ss|trojan|hysteria2?)://\S+", re.I),
    re.compile(r"\bBearer\s+[A-Za-z0-9._~+/=-]{8,}", re.I),
]

FIXED_NEEDS_HUMAN_COMMENT = (
    "自动修补引擎未能生成满足安全边界的候选补丁，已标记 `needs-human` 并上报枢纽由维护者人工审阅。\n\n"
    "***\n*自动回复，由维护者复核*"
)


ALLOWED_TOP_DIRS = frozenset({"scripts", "plugin", "sh", "site", "docs", "data", "i18n"})


def is_allowed_autofix_path(rel_path: str) -> bool:
    if not isinstance(rel_path, str) or not rel_path or rel_path != rel_path.strip():
        return False
    if "\\" in rel_path or "\x00" in rel_path:
        return False
    segs = rel_path.split("/")
    if not segs or any(s in ("", ".", "..") for s in segs):
        return False
    norm = "/".join(segs)
    if segs[0] in (".github", "dist"):
        return False
    if norm == "plugin/merlinray/res/release-pubkey.pem":
        return False
    if norm == "install.sh":
        return True
    return len(segs) >= 2 and segs[0] in ALLOWED_TOP_DIRS


def http_json(method: str, url: str, headers: dict = None, body_obj=None, timeout: int = 60) -> tuple[int, dict | list]:
    hdrs = {"User-Agent": "issue-autofix-bot", **(headers or {})}
    data = json.dumps(body_obj, ensure_ascii=False).encode("utf-8") if body_obj is not None else None
    if data is not None:
        hdrs.setdefault("Content-Type", "application/json; charset=utf-8")
    req = urllib.request.Request(url, data=data, headers=hdrs, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read().decode("utf-8", errors="replace")
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw}


def mint_scoped_app_token(repo: str) -> str:
    app_id = os.environ["BOT_APP_ID"].strip()
    pem_text = os.environ["BOT_APP_PRIVATE_KEY"].strip()
    now = int(time.time())
    b64u = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=").decode("ascii")
    h = b64u(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    p = b64u(json.dumps({"iat": now - 60, "exp": now + 540, "iss": app_id}).encode())
    signing_input = f"{h}.{p}".encode("ascii")

    with tempfile.NamedTemporaryFile("w", suffix=".pem", delete=False, encoding="utf-8") as tf:
        tf.write(pem_text + "\n")
        pem_path = tf.name
    try:
        sig = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", pem_path],
            input=signing_input,
            capture_output=True,
            check=True,
        ).stdout
    finally:
        os.unlink(pem_path)

    jwt = f"{h}.{p}.{b64u(sig)}"
    gh_hdr = {
        "Authorization": f"Bearer {jwt}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    st_i, inst = http_json("GET", f"https://api.github.com/repos/{repo}/installation", headers=gh_hdr)
    if st_i != 200:
        raise RuntimeError(f"Installation lookup failed: HTTP {st_i}")
    st_t, tok_obj = http_json(
        "POST",
        f"https://api.github.com/app/installations/{inst['id']}/access_tokens",
        headers=gh_hdr,
        body_obj={"permissions": {"contents": "write", "pull_requests": "write", "issues": "write"}},
    )
    if st_t != 201:
        raise RuntimeError(f"Token mint failed: HTTP {st_t}")
    return tok_obj["token"]


def fetch_oidc_jwt() -> str:
    req_url = os.environ["ACTIONS_ID_TOKEN_REQUEST_URL"]
    req_tok = os.environ["ACTIONS_ID_TOKEN_REQUEST_TOKEN"]
    sep = "&" if "?" in req_url else "?"
    st, obj = http_json(
        "GET",
        f"{req_url}{sep}audience=issue-api",
        headers={"Authorization": f"Bearer {req_tok}", "Accept": "application/json; api-version=2.0"},
    )
    if st != 200 or not obj.get("value"):
        raise RuntimeError(f"OIDC token fetch failed: HTTP {st}")
    return obj["value"]


def gh_bot(bot_tok: str, method: str, path: str, body=None) -> tuple[int, dict | list]:
    return http_json(
        method,
        f"https://api.github.com{path}",
        headers={
            "Authorization": f"Bearer {bot_tok}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        },
        body_obj=body,
    )


def select_candidate_files(issue_text: str) -> dict[str, str]:
    candidates: list[pathlib.Path] = []
    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(ROOT).as_posix()
        if any(part in {".git", "node_modules", ".wrangler", ".astro", "dist"} for part in p.parts):
            continue
        if not is_allowed_autofix_path(rel):
            continue
        if p.suffix.lower() in {".png", ".jpg", ".ico", ".gz", ".zip", ".woff2", ".lock"} or p.name == "package-lock.json":
            continue
        candidates.append(p)

    # Score candidate files by explicit path mention or keyword overlap
    scored = []
    low_issue = issue_text.lower()
    for p in candidates:
        rel = p.relative_to(ROOT).as_posix()
        score = 0
        if rel.lower() in low_issue or p.name.lower() in low_issue:
            score += 50
        if "model" in low_issue or "机型" in low_issue or "rt-" in low_issue:
            if "models.json" in rel:
                score += 40
        if score > 0 or len(candidates) <= 6:
            scored.append((score, rel, p))

    scored.sort(key=lambda x: (-x[0], x[1]))
    selected: dict[str, str] = {}
    total_chars = 0
    for _, rel, p in scored[:5]:
        txt = p.read_text(encoding="utf-8", errors="replace")
        if len(txt) > 18000:
            continue
        if total_chars + len(txt) > 36000:
            break
        selected[rel] = txt
        total_chars += len(txt)
    return selected


def escalate_to_hub(oidc_jwt: str, bot_tok: str, repo: str, iss_num: int, summary: str) -> None:
    gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
    gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
    http_json(
        "POST",
        API_TRIAGE_URL,
        headers={"Authorization": f"Bearer {oidc_jwt}"},
        body_obj={
            "schema_version": "1.0",
            "mode": "escalate",
            "issue_number": iss_num,
            "kind": "tier1_no_patch",
            "summary": summary[:300],
            "url": f"https://github.com/{repo}/issues/{iss_num}",
        },
    )


def main() -> None:
    repo = os.environ["GITHUB_REPOSITORY"]
    ev = json.loads(pathlib.Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding="utf-8"))

    if "issue" in ev:
        issue = ev["issue"]
        label_name = (ev.get("label") or {}).get("name", "")
        if label_name not in ("new-model", "data-gap", "bug"):
            print(f"[SKIP] Label '{label_name}' is not an autofix trigger.")
            return
        iss_num = int(issue["number"])
    else:
        iss_num = int((ev.get("inputs") or {}).get("issue_number", "0"))
        if not iss_num:
            return
        bot_tok_tmp = mint_scoped_app_token(repo)
        st_i, issue = gh_bot(bot_tok_tmp, "GET", f"/repos/{repo}/issues/{iss_num}")
        if st_i != 200:
            return

    bot_tok = mint_scoped_app_token(repo)
    oidc_jwt = fetch_oidc_jwt()

    raw_issue_text = f"{issue.get('title', '')}\n{issue.get('body', '')}"
    for pat in CREDENTIAL_PATTERNS:
        if pat.search(raw_issue_text):
            print("[SKIP] Credential pattern detected in issue; aborting autofix.")
            return

    files_ctx = select_candidate_files(raw_issue_text)
    if not files_ctx:
        escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, "No allowed candidate files matched issue context")
        return

    st_af, af_res = http_json(
        "POST",
        API_TRIAGE_URL,
        headers={"Authorization": f"Bearer {oidc_jwt}"},
        body_obj={
            "schema_version": "1.0",
            "mode": "autofix_patch",
            "repo": repo,
            "issue_number": iss_num,
            "issue_title": issue.get("title", "")[:300],
            "issue_body": (issue.get("body") or "")[:4000],
            "repository_files": files_ctx,
        },
        timeout=65,
    )

    if st_af != 200 or af_res.get("status") != "ok" or not af_res.get("patch"):
        print(f"[ESCALATE] Tier-1 autofix returned status={af_res.get('status')}")
        escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Tier-1 autofix status={af_res.get('status', 'error')}")
        return

    edits = af_res["patch"].get("edits") or []
    updated_blobs: dict[str, str] = {}

    for ed in edits:
        raw_rel = ed.get("path")
        search_s = ed.get("search")
        replace_s = ed.get("replace")
        if not is_allowed_autofix_path(raw_rel) or not isinstance(replace_s, str):
            escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Disallowed or malformed edit target: {raw_rel}")
            return
        rel = "/".join(raw_rel.split("/"))

        target_file = ROOT / rel
        cur_txt = updated_blobs.get(rel, target_file.read_text(encoding="utf-8") if target_file.is_file() else "")
        if isinstance(search_s, str) and search_s:
            if search_s not in cur_txt:
                escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Exact search block mismatch in {rel}")
                return
            new_txt = cur_txt.replace(search_s, replace_s, 1)
        elif not target_file.exists():
            new_txt = replace_s
        else:
            escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Empty search block on existing file {rel}")
            return

        new_txt = new_txt.replace("\r\n", "\n").replace("\r", "\n")
        if not new_txt.endswith("\n"):
            new_txt += "\n"

        # Hard safety checks on patched text
        if "-----BEGIN " in new_txt:
            escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, "Rejected key header in generated patch")
            return
        if rel.endswith(".json"):
            try:
                json.loads(new_txt)
            except Exception:
                escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Generated invalid JSON for {rel}")
                return
        if rel.endswith((".md", ".html", ".astro", ".asp", ".svg")):
            if any(ch in new_txt for ch in FORBIDDEN_PUNCT):
                escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Forbidden punctuation in {rel}")
                return
        # Reject suspicious remote shell download/execution injections (S-06 defense!)
        added_only = set(new_txt.splitlines()) - set(cur_txt.splitlines())
        for aln in added_only:
            if re.search(r"\b(?:curl|wget)\b.*\|\s*(?:ba)?sh\b", aln, re.I) or "/dev/tcp/" in aln:
                escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, f"Suspicious shell network execution rejected in {rel}")
                return

        if new_txt != cur_txt:
            updated_blobs[rel] = new_txt

    if not updated_blobs:
        escalate_to_hub(oidc_jwt, bot_tok, repo, iss_num, "No effective file modifications produced")
        return

    # Commit atomically to autofix/issue-<N> via GitHub Git Data API
    _, main_ref = gh_bot(bot_tok, "GET", f"/repos/{repo}/git/ref/heads/main")
    base_sha = main_ref["object"]["sha"]
    _, base_commit = gh_bot(bot_tok, "GET", f"/repos/{repo}/git/commits/{base_sha}")
    base_tree_sha = base_commit["tree"]["sha"]

    tree_entries = []
    for rel, content in updated_blobs.items():
        _, b_res = gh_bot(bot_tok, "POST", f"/repos/{repo}/git/blobs", {"content": content, "encoding": "utf-8"})
        f_path = ROOT / rel
        is_exec = rel.endswith(".sh") or (f_path.is_file() and os.access(f_path, os.X_OK))
        tree_entries.append({
            "path": rel,
            "mode": "100755" if is_exec else "100644",
            "type": "blob",
            "sha": b_res["sha"],
        })

    _, new_tree = gh_bot(bot_tok, "POST", f"/repos/{repo}/git/trees", {"base_tree": base_tree_sha, "tree": tree_entries})
    _, new_commit = gh_bot(
        bot_tok,
        "POST",
        f"/repos/{repo}/git/commits",
        {"message": f"fix(autofix): candidate patch for issue #{iss_num}", "tree": new_tree["sha"], "parents": [base_sha]},
    )
    branch_name = f"autofix/issue-{iss_num}"
    st_br, _ = gh_bot(bot_tok, "GET", f"/repos/{repo}/git/ref/heads/{branch_name}")
    if st_br == 200:
        gh_bot(bot_tok, "PATCH", f"/repos/{repo}/git/refs/heads/{branch_name}", {"sha": new_commit["sha"], "force": True})
    else:
        gh_bot(bot_tok, "POST", f"/repos/{repo}/git/refs", {"ref": f"refs/heads/{branch_name}", "sha": new_commit["sha"]})

    # Open Draft PR (zero model free text in PR body!)
    touched_list = "\n".join(f"- `{r}`" for r in sorted(updated_blobs.keys()))
    pr_body = (
        f"Automated Draft PR for #{iss_num}.\n\n"
        f"### Touched Files\n{touched_list}\n\n"
        "Awaiting required CI checks and second-tier automated verification."
    )
    _, open_prs = gh_bot(bot_tok, "GET", f"/repos/{repo}/pulls?state=open&head=dohwanyeo:{branch_name}")
    if isinstance(open_prs, list) and open_prs:
        pr_obj = open_prs[0]
    else:
        st_pr, pr_obj = gh_bot(
            bot_tok,
            "POST",
            f"/repos/{repo}/pulls",
            {
                "title": f"fix(autofix): candidate patch for issue #{iss_num}",
                "head": branch_name,
                "base": "main",
                "body": pr_body,
                "draft": True,
            },
        )
        if st_pr != 201:
            raise RuntimeError(f"Failed to create Draft PR: HTTP {st_pr} {pr_obj}")

    pr_num = pr_obj["number"]
    gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{pr_num}/labels", {"labels": ["awaiting-cto-audit"]})
    gh_bot(
        bot_tok,
        "POST",
        f"/repos/{repo}/issues/{iss_num}/comments",
        {
            "body": (
                f"已针对本帖生成候选修复补丁 Draft PR #{pr_num}，正在执行自动化门禁与二级审阅。\n\n"
                "***\n*自动回复，由维护者复核*"
            )
        },
    )
    print(f"[PASS] Opened Draft PR #{pr_num} on branch {branch_name} ({new_commit['sha'][:12]}).")


if __name__ == "__main__":
    main()
