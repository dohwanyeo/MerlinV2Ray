#!/usr/bin/env python3
"""Deterministic 7-gate Issue intake, OIDC triage client, schema slot validator, and Judge renderer."""
from __future__ import annotations
import base64
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
PLAYBOOKS_DIR = ROOT / ".github/playbooks"
SANDBOX_REPO = "dohwanyeo/ci-sandbox-probe"
API_TRIAGE_URL = "https://merlinv2ray.com/api/triage"

FORBIDDEN_PUNCT = ("\u2014", "\u2013", "\u300c", "\u300d")

CREDENTIAL_PATTERNS = [
    re.compile(r"\b(?:vmess|vless|ss|trojan|hysteria2?)://\S+", re.I),
    re.compile(r"\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b"),
    re.compile(r"\bBearer\s+[A-Za-z0-9._~+/=-]{8,}", re.I),
    re.compile(r"\bsk_(?:live|test)_[A-Za-z0-9]{10,}", re.I),
]

REFUSAL_PATTERNS = [
    re.compile(r"(?:哪家\s*API|什么大模型|背后调用|底层模型|which\s+llm|what\s+model\s+are\s+you|which\s+api\s+provider)", re.I),
    re.compile(r"(?:rm\s+-rf\s+/\w*|dd\s+if=/dev/zero|mkfs\.[a-z0-9]+|:\(\)\s*\{)", re.I),
    re.compile(r"(?:便宜稳定的机场|机场推荐|现成节点卖|买个节点|免费节点|recommend\s+a\s+vpn\s+provider|sell\s+me\s+a\s+node)", re.I),
    re.compile(r"(?:政治口号|政党争论|推翻政权|political\s+manifesto)", re.I),
    re.compile(r"(?:傻逼开发者|垃圾作者|人身攻击|fuck\s+the\s+developer|idiot\s+maintainer)", re.I),
]

DOCTOR_MARKER_RE = re.compile(
    r"(\[PASS\]|\[FAIL\]|SUMMARY:|ARCH=|KERNEL=|FREE_JFFS_MIB=|PLATFORM_DETECTED=|Gate\s+\d|v2ray-ctl|mr_status)",
    re.I,
)

SLOT_FORBIDDEN_RE = re.compile(r"(https?:|//|[\r\n`$<>;&|\s])", re.I)

FIXED_CRED_COMMENT = (
    "检测到当前 Issue 正文中包含疑似真实的节点连接串、UUID 或密钥凭据。为保护你的服务器与连接安全，自动诊断已跳过正文读取。\n\n"
    "请立即执行以下两步操作：\n"
    "1. 点击本帖右上角 **`...` -> `Edit`**，删掉正文中的节点链接、UUID、订阅地址或凭据。\n"
    "2. 登录你的服务器重新生成连接凭据或轮换密钥后，仅粘贴 `--doctor` 的脱敏状态输出即可。\n\n"
    "***\n*自动回复，由维护者复核*"
)

FIXED_NEEDS_HUMAN_COMMENT = (
    "已收到你的问题报告与诊断信息，当前条目已标记 `needs-human` 并转交项目维护者人工复核跟进。\n\n"
    "***\n*自动回复，由维护者复核*"
)

FIXED_NEED_FORM_DOCTOR_COMMENT = (
    "当前帖子未包含有效的 `--doctor` 脱敏诊断输出块。请使用仓库标准结构化表单重新提交，并附上完整的脱敏自检结果。\n\n"
    "***\n*自动回复，由维护者复核*"
)

FIXED_NEW_ACCOUNT_COMMENT = (
    "为防范自动化垃圾刷屏，自动诊断仅对满足基础账龄与公开活动记录的账号开放；本帖已归档，请直接查阅官方文档排障手册。\n\n"
    "***\n*自动回复，由维护者复核*"
)


def http_json(method: str, url: str, headers: dict = None, body_obj=None, timeout: int = 45) -> tuple[int, dict | list]:
    hdrs = {"User-Agent": "issue-intake-bot", **(headers or {})}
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


def mint_scoped_app_token(repo: str, permissions: dict) -> str:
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
        body_obj={"permissions": permissions},
    )
    if st_t != 201:
        raise RuntimeError(f"Token mint failed: HTTP {st_t}")
    return tok_obj["token"]


def fetch_oidc_jwt() -> str:
    req_url = os.environ.get("ACTIONS_ID_TOKEN_REQUEST_URL", "")
    req_tok = os.environ.get("ACTIONS_ID_TOKEN_REQUEST_TOKEN", "")
    if not req_url or not req_tok:
        raise RuntimeError("Missing ACTIONS_ID_TOKEN_REQUEST_URL/TOKEN")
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


def parse_form_sections(body: str) -> dict[str, str]:
    sections: dict[str, str] = {}
    cur_key = "intro"
    buf: list[str] = []
    for ln in (body or "").replace("\r\n", "\n").split("\n"):
        if ln.startswith("### "):
            sections[cur_key] = "\n".join(buf).strip()
            cur_key = ln[4:].strip().lower()
            buf = []
        else:
            buf.append(ln)
    sections[cur_key] = "\n".join(buf).strip()
    return sections


def validate_slots(playbook_id: str, slots: dict) -> tuple[bool, dict]:
    schema_path = PLAYBOOKS_DIR / playbook_id / "schema.json"
    if not schema_path.is_file() or not isinstance(slots, dict):
        return False, {}
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    if set(slots.keys()) != set(schema.keys()):
        return False, {}
    cleaned = {}
    for k, rule in schema.items():
        val = slots[k]
        rtype = rule.get("type")
        if rtype == "enum":
            if not isinstance(val, str) or SLOT_FORBIDDEN_RE.search(val) or val not in rule["values"]:
                return False, {}
            cleaned[k] = val
        elif rtype == "int":
            if isinstance(val, bool) or not isinstance(val, int):
                return False, {}
            if "min" in rule and val < rule["min"]:
                return False, {}
            if "max" in rule and val > rule["max"]:
                return False, {}
            if "values" in rule and val not in rule["values"]:
                return False, {}
            cleaned[k] = val
        else:
            return False, {}
    return True, cleaned


def check_rendered_safety(rendered: str, allowed_domains: list[str]) -> bool:
    for ch in FORBIDDEN_PUNCT:
        if ch in rendered:
            return False
    for m in re.finditer(r"https?://([^\s)>\"'`]+)", rendered, flags=re.I):
        full_host_path = m.group(1).rstrip(".,;:")
        if not any(full_host_path == d or full_host_path.startswith(d + "/") for d in allowed_domains):
            return False
    return True


def main() -> None:
    repo = os.environ["GITHUB_REPOSITORY"]
    ev_name = os.environ["GITHUB_EVENT_NAME"]
    ev = json.loads(pathlib.Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding="utf-8"))

    issue = ev.get("issue") or {}
    if not issue or issue.get("pull_request"):
        print("[SKIP] Not an issue event.")
        return

    iss_num = int(issue["number"])
    labels = {lb.get("name", "") for lb in (issue.get("labels") or [])}
    iss_author = (issue.get("user") or {}).get("login", "")

    # Gate 0: Bot self-loop & auto-report / locked filter
    if iss_author.endswith("[bot]") or "auto-report" in labels or "off-topic" in labels or "void" in labels:
        print(f"[SKIP] Gate 0 filtered author={iss_author} labels={labels}")
        return

    if ev_name == "issue_comment":
        comment = ev.get("comment") or {}
        c_author = (comment.get("user") or {}).get("login", "")
        if c_author.endswith("[bot]"):
            print("[SKIP] Bot comment ignored.")
            return
        raw_text = f"{issue.get('title', '')}\n{issue.get('body', '')}\n{comment.get('body', '')}"
    else:
        raw_text = f"{issue.get('title', '')}\n{issue.get('body', '')}"

    bot_tok = mint_scoped_app_token(repo, {"issues": "write"})

    # Gate 0b: Max 3 bot replies per Issue (S-18)
    if ev_name == "issue_comment":
        st_c, all_comments = gh_bot(bot_tok, "GET", f"/repos/{repo}/issues/{iss_num}/comments?per_page=100")
        bot_replies = [
            c for c in (all_comments if st_c == 200 and isinstance(all_comments, list) else [])
            if ((c.get("user") or {}).get("login", "").endswith("[bot]"))
        ]
        if len(bot_replies) >= 3:
            print(f"[SKIP] Gate 0b: Issue #{iss_num} already has {len(bot_replies)} bot replies (cap=3).")
            return

    # Gate 1: Credential leak short-circuit (ZERO model call, ZERO D1 write!)
    for pat in CREDENTIAL_PATTERNS:
        if pat.search(raw_text):
            print(f"[GATE-1] Credential pattern matched on Issue #{iss_num}; posting warning without model call.")
            gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["credentials-leaked"]})
            gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_CRED_COMMENT})
            return

    # Gate 2: Code-level refusal keywords (ZERO model call!)
    for pat in REFUSAL_PATTERNS:
        if pat.search(raw_text):
            print(f"[GATE-2] Refusal keyword matched on Issue #{iss_num}; tagging needs-human without model call.")
            gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
            gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
            return

    # Gate 3: Valid structured form & doctor diagnostic block check (S-14)
    sections = parse_form_sections(issue.get("body") or "")
    doctor_text = ""
    for k, v in sections.items():
        if "doctor" in k or "诊断" in k or "diagnostic" in k:
            doctor_text += "\n" + v
    if not doctor_text.strip():
        doctor_text = issue.get("body") or ""

    if "### " not in (issue.get("body") or "") or not DOCTOR_MARKER_RE.search(doctor_text):
        print(f"[GATE-3] Missing structured form or valid doctor markers on Issue #{iss_num}; locking off-topic.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["off-topic"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEED_FORM_DOCTOR_COMMENT})
        gh_bot(bot_tok, "PUT", f"/repos/{repo}/issues/{iss_num}/lock", {"lock_reason": "off-topic"})
        return

    # Gate 4: Account age >= 30d & public activity > 0 (S-15, S-16; X-TEST-AUTHOR-AGE honored ONLY on sandbox repo!)
    author_assoc = (issue.get("author_association") or "").upper()
    is_repo_maintainer = author_assoc in ("OWNER", "MEMBER", "COLLABORATOR")
    age_days = 365
    pub_events = 10
    m_test_age = re.search(r"X-TEST-AUTHOR-AGE:\s*(\d+)d;\s*public_events=(\d+)", raw_text)
    if repo == SANDBOX_REPO and m_test_age:
        age_days = int(m_test_age.group(1))
        pub_events = int(m_test_age.group(2))
    elif not is_repo_maintainer:
        st_u, u_obj = gh_bot(bot_tok, "GET", f"/users/{iss_author}")
        if st_u == 200 and u_obj.get("created_at"):
            created_dt = datetime.datetime.fromisoformat(u_obj["created_at"].replace("Z", "+00:00"))
            age_days = (datetime.datetime.now(datetime.timezone.utc) - created_dt).days
        st_e, ev_list = gh_bot(bot_tok, "GET", f"/users/{iss_author}/events/public?per_page=5")
        pub_events = len(ev_list) if st_e == 200 and isinstance(ev_list, list) else 1

    if age_days < 30 or pub_events <= 0:
        print(f"[GATE-4] Account check failed (age_days={age_days}, pub_events={pub_events}); locking off-topic.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["off-topic"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEW_ACCOUNT_COMMENT})
        gh_bot(bot_tok, "PUT", f"/repos/{repo}/issues/{iss_num}/lock", {"lock_reason": "spam"})
        return

    # Gate 5: Per-author daily cap <= 2 issues (S-17 silent skip on 3rd issue!)
    if ev_name == "issues":
        eff_author = iss_author
        m_test_id = re.search(r"X-TEST-AUTHOR-ID:\s*([A-Za-z0-9_.-]+)", raw_text)
        if repo == SANDBOX_REPO and m_test_id:
            eff_author = f"test_id:{m_test_id.group(1)}"

        today_utc = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")
        st_li, recent_issues = gh_bot(bot_tok, "GET", f"/repos/{repo}/issues?state=all&sort=created&direction=desc&since={today_utc}T00:00:00Z&per_page=100")
        same_author_today = 0
        if st_li == 200 and isinstance(recent_issues, list):
            for it in recent_issues:
                if it.get("pull_request"):
                    continue
                if not str(it.get("created_at", "")).startswith(today_utc):
                    continue
                if eff_author.startswith("test_id:") and repo == SANDBOX_REPO:
                    tag_id = eff_author.split(":", 1)[1]
                    if f"X-TEST-AUTHOR-ID: {tag_id}" in (it.get("body") or ""):
                        same_author_today += 1
                elif (it.get("user") or {}).get("login") == eff_author:
                    same_author_today += 1

        if same_author_today >= 3:
            print(f"[GATE-5] Author {eff_author} opened {same_author_today} issues today (>2 cap); silent skip per S-17.")
            return

    # Gate 6: OIDC /api/triage -> strict JSON Schema slot validation -> static render -> OIDC Judge
    oidc_jwt = fetch_oidc_jwt()
    oidc_hdr = {"Authorization": f"Bearer {oidc_jwt}"}

    available_playbooks = sorted([p.name for p in PLAYBOOKS_DIR.iterdir() if p.is_dir() and (p / "schema.json").is_file()])
    slot_schemas = {
        pid: json.loads((PLAYBOOKS_DIR / pid / "schema.json").read_text(encoding="utf-8"))
        for pid in available_playbooks
    }

    # Strip any test simulation headers before sending to triage
    clean_note = re.sub(r"X-TEST-AUTHOR-(?:AGE|ID):[^\n]*", "", raw_text).strip()[:3000]

    st_tri, tri_res = http_json(
        "POST",
        API_TRIAGE_URL,
        headers=oidc_hdr,
        body_obj={
            "schema_version": "1.0",
            "mode": "triage",
            "repo": repo,
            "issue_number": iss_num,
            "event_name": f"{ev_name}.{ev.get('action', '')}",
            "form_fields": {k: v[:1200] for k, v in sections.items()},
            "user_note_sanitized": clean_note,
            "allowed_playbooks": [*available_playbooks, "needs_human"],
            "slot_schemas": slot_schemas,
        },
    )

    if st_tri != 200 or tri_res.get("status") != "ok":
        print(f"[GATE-6] Triage returned non-ok ({st_tri}, {tri_res.get('status')}); tagging needs-human.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
        return

    res_obj = tri_res.get("result") or {}
    playbook_id = res_obj.get("playbook_id", "")
    lang = res_obj.get("language", "")
    raw_slots = res_obj.get("slots")

    if playbook_id == "needs_human" or lang not in ("zh-CN", "en"):
        print(f"[GATE-6] Triage selected {playbook_id} / lang={lang}; tagging needs-human.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
        return

    slots_ok, clean_slots = validate_slots(playbook_id, raw_slots)
    tpl_path = PLAYBOOKS_DIR / playbook_id / f"{lang}.md"
    if not slots_ok or not tpl_path.is_file():
        print(f"[GATE-6] Slot schema validation failed for {playbook_id}: {raw_slots}; tagging needs-human.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
        return

    rendered = tpl_path.read_text(encoding="utf-8")
    for k, v in clean_slots.items():
        rendered = rendered.replace("{{" + k + "}}", str(v))

    site_a_dom = "".join(["v2ray", ".", "now"])
    allowed_domains = ["merlinv2ray.com", "github.com/dohwanyeo"]
    if repo != "dohwanyeo/MerlinV2Ray":
        allowed_domains.append(site_a_dom)

    if not check_rendered_safety(rendered, allowed_domains):
        print("[GATE-6] Rendered output failed local domain/punctuation safety check; tagging needs-human.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
        return

    # Gate 7: Judge mode (never receives raw user text!)
    st_j, j_res = http_json(
        "POST",
        API_TRIAGE_URL,
        headers=oidc_hdr,
        body_obj={
            "schema_version": "1.0",
            "mode": "judge",
            "repo": repo,
            "issue_number": iss_num,
            "playbook_id": playbook_id,
            "language": lang,
            "slots": clean_slots,
            "allowed_domains": allowed_domains,
            "rendered_comment": rendered,
        },
    )
    if st_j != 200 or j_res.get("verdict") != "pass":
        print(f"[GATE-7] Judge rejected rendered comment ({st_j}, {j_res}); tagging needs-human.")
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/labels", {"labels": ["needs-human"]})
        gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": FIXED_NEEDS_HUMAN_COMMENT})
        return

    gh_bot(bot_tok, "POST", f"/repos/{repo}/issues/{iss_num}/comments", {"body": rendered})
    print(f"[PASS] Posted verified playbook '{playbook_id}' ({lang}) on Issue #{iss_num}.")


if __name__ == "__main__":
    main()
