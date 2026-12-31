#!/usr/bin/env python3
"""MerlinV2Ray static & archive verification gates (Gates 1, 2, and 5)."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[1]
PLATFORMS = ("arm", "hnd", "hnd_v8", "qca", "mtk", "ipq32", "ipq64")
OLD_ILLEGAL_RE = re.compile(r"(ss|ssr|shadowsocks|shadowsocksr|v2ray|trojan|clash|wireguard|koolss|brook)")
ROGSOFT_ENDPOINT_MAP = {
    "arm": "arm384",
    "hnd": "hnd",
    "hnd_v8": "hnd",
    "qca": "qca",
    "mtk": "mtk",
    "ipq32": "ipq32",
    "ipq64": "ipq64",
}


def fail(msg: str) -> None:
    print(f"[FAIL] {msg}", file=sys.stderr)
    sys.exit(1)


def gate1_softcenter_contract(check_dist: bool) -> None:
    for sh_p in [*list((ROOT / "plugin/merlinray").rglob("*.sh")), ROOT / "sh/install.sh", *list((ROOT / "tests").rglob("*.sh"))]:
        if b"\r" in sh_p.read_bytes():
            fail(f"{sh_p.relative_to(ROOT)} contains CRLF")
    inst = (ROOT / "plugin/merlinray/install.sh").read_bytes()
    inst_txt = inst.decode("utf-8")
    for evil in ("detect_package", "ks_tar_install"):
        if evil in inst_txt:
            fail(f"install.sh contains forbidden software-center trigger string: {evil}")
    if "XU6J03M6" not in inst_txt:
        fail("install.sh missing KoolCenter completion sentinel XU6J03M6")

    asp = (ROOT / "plugin/merlinray/webs/Module_merlinray.asp").read_text(encoding="utf-8")
    skin_lines = [ln for ln in asp.splitlines() if all(w in ln for w in ("body", "app", "onload", "skin"))]
    if not skin_lines:
        fail("Module_merlinray.asp missing single-line sc_skin body signature")

    for plat in PLATFORMS:
        tar_name = f"merlinray_{plat}.tar.gz"
        if OLD_ILLEGAL_RE.search(tar_name):
            fail(f"{tar_name} trips legacy detect_package keyword filter")

    if check_dist:
        dist = ROOT / "dist"
        vjson = json.loads((dist / "version.json").read_text(encoding="utf-8"))
        rn_txt = (ROOT / "RELEASE_NOTES.md").read_text(encoding="utf-8")
        import math
        real_mibs = [round((dist / f"merlinray_{p}.tar.gz").stat().st_size / 1048576, 2) for p in PLATFORMS if (dist / f"merlinray_{p}.tar.gz").exists()]
        if len(real_mibs) != len(PLATFORMS):
            fail("Missing one or more merlinray_<plat>.tar.gz archives in dist/")
        min_mib, max_mib = min(real_mibs), max(real_mibs)
        rec_mib = max(15, int(math.ceil(max_mib * 2.0)))
        exp_range = f"单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB`"
        if exp_range not in rn_txt:
            fail(f"RELEASE_NOTES.md MiB range mismatch: expected {exp_range!r}")
        for rname in ("README.md", "README.en.md"):
            rtxt = (ROOT / rname).read_text(encoding="utf-8")
            m_faq = re.search(r"<!-- FAQ4_DIST_SIZE_START -->(.*?)<!-- FAQ4_DIST_SIZE_END -->", rtxt, flags=re.S)
            if not m_faq:
                fail(f"B5: {rname} missing <!-- FAQ4_DIST_SIZE_START --> ... <!-- FAQ4_DIST_SIZE_END --> markers")
            faq_blk = m_faq.group(1)
            exp_faq_range = f"`{min_mib:.2f} ~ {max_mib:.2f} MiB`"
            exp_faq_rec = f"`{rec_mib} MiB`"
            if exp_faq_range not in faq_blk or exp_faq_rec not in faq_blk:
                fail(f"B5: {rname} FAQ4 numbers do not match dist computed values ({exp_faq_range}, {exp_faq_rec}):\n{faq_blk.strip()}")
        zh_full = (ROOT / "README.md").read_text(encoding="utf-8")
        en_full = (ROOT / "README.en.md").read_text(encoding="utf-8")
        copy_full = (ROOT / "site/src/data/copy.ts").read_text(encoding="utf-8")
        exp_zh_pre = f"不少于 **`{rec_mib} MiB`**（单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB`，余量用于升级前完整快照校验）"
        exp_en_pre = f"at least **`{rec_mib} MiB`** free `/jffs` space (`{min_mib:.2f} ~ {max_mib:.2f} MiB` tarball plus backup snapshot headroom)"
        if exp_zh_pre not in zh_full or f"单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB` 轻量落地" not in zh_full:
            fail(f"B5/C1: README.md prerequisite or intro MiB range does not match dist ({min_mib:.2f} ~ {max_mib:.2f} MiB, {rec_mib} MiB)")
        if exp_en_pre not in en_full or f"compact `{min_mib:.2f} ~ {max_mib:.2f} MiB` offline archives" not in en_full:
            fail(f"B5/C1: README.en.md prerequisite or intro MiB range does not match dist ({min_mib:.2f} ~ {max_mib:.2f} MiB, {rec_mib} MiB)")
        for copy_tok, exp_cnt in (
            (f"{min_mib:.2f} 至 {max_mib:.2f} MiB", 3),
            (f"{min_mib:.2f}~{max_mib:.2f} MiB", 2),
            (f"Upload {min_mib:.2f}-{max_mib:.2f} MiB offline packages", 1),
            (f"{min_mib:.2f} to {max_mib:.2f} MiB", 2),
        ):
            if copy_full.count(copy_tok) != exp_cnt:
                fail(f"B5/C1: site/src/data/copy.ts expected {exp_cnt}x {copy_tok!r}, found {copy_full.count(copy_tok)}")
        for plat in PLATFORMS:
            tar_path = dist / f"merlinray_{plat}.tar.gz"
            if not tar_path.exists():
                fail(f"Missing built archive: {tar_path}")
            size = tar_path.stat().st_size
            if size >= 10 * 1024 * 1024:
                fail(f"{tar_path.name} exceeds 10MB budget: {size} bytes")
            if plat not in vjson.get("packages", {}):
                fail(f"version.json missing platform {plat}")
            if vjson["packages"][plat]["bytes"] != size:
                fail(f"version.json bytes mismatch for {plat}: {vjson['packages'][plat]['bytes']} != {size}")
            exp_pkg_token = f"- `{tar_path.name}` (`{vjson['packages'][plat]['mib']:.2f} MiB`, `{size:,} B`)"
            if exp_pkg_token not in rn_txt:
                fail(f"RELEASE_NOTES.md stale size for {plat}: expected {exp_pkg_token!r}")
            with tarfile.open(tar_path, "r:gz") as tf:
                names = set(tf.getnames())
                for req in (
                    "merlinray/install.sh",
                    "merlinray/uninstall.sh",
                    "merlinray/version",
                    "merlinray/.arch",
                    "merlinray/.valid",
                    "merlinray/bin/xray",
                    "merlinray/bin/chinadns-ng",
                    "merlinray/webs/Module_merlinray.asp",
                    "merlinray/scripts/mr_config.sh",
                    "merlinray/scripts/mr_sub.sh",
                ):
                    if req not in names:
                        fail(f"{tar_path.name} missing required member {req}")
                valid_tags = tf.extractfile("merlinray/.valid").read().decode("utf-8").split()
                norm_tags = ["hnd" if t in ("hnd_v7", "hnd_v8") else t for t in valid_tags]
                expected_valid = ROGSOFT_ENDPOINT_MAP[plat]
                if expected_valid not in norm_tags:
                    fail(f"{tar_path.name} .valid {valid_tags} fails package_supports({expected_valid})")
    stale_re = re.compile(r"6\.[1]3\s*(?:~|-|至|to)\s*7\.[2]6")
    for srel in ("README.md", "README.en.md", "site/src/data/copy.ts", "RELEASE_NOTES.md", "books/BOOK.md"):
        sp = ROOT / srel
        if sp.is_file() and stale_re.search(sp.read_text(encoding="utf-8")):
            fail(f"C1: outdated MiB range still present in {srel}")
    print("[PASS] Gate 1: SoftCenter offline installer contract & dual anti-block rules verified.")


def gate2_network_symmetry() -> None:
    cfg = (ROOT / "plugin/merlinray/scripts/mr_config.sh").read_text(encoding="utf-8")
    inst = (ROOT / "plugin/merlinray/install.sh").read_text(encoding="utf-8")
    uninst = (ROOT / "plugin/merlinray/uninstall.sh").read_text(encoding="utf-8")
    for token in ("MERLINRAY", "MR_LAN_DNS", "MERLINRAY_FWD", "mr_whitelist", "mr_blacklist", "mr_gfwlist", "mr_chnroute", "MERLINRAY_HOOK", "mr_sub_sync", "mr_watchdog"):
        if cfg.count(token) < 2:
            fail(f"mr_config.sh lacks symmetric setup/teardown for {token}")
    if "mr_config.sh stop" not in uninst:
        fail("uninstall.sh does not invoke mr_config.sh stop before file removal")
    for sfile in [*list((ROOT / "plugin/merlinray").rglob("*.sh")), ROOT / "sh/install.sh"]:
        stxt = sfile.read_text(encoding="utf-8")
        if "killall " in stxt:
            fail(f"{sfile.relative_to(ROOT)} uses generic killall (must use owned PID file)")
        if re.search(r"\bflock\s+-[A-Za-z]*w", stxt):
            fail(f"{sfile.relative_to(ROOT)} uses flock -w (unsupported by Asuswrt-Merlin BusyBox flock)")
        for idx, line in enumerate(stxt.splitlines(), 1):
            if not line.lstrip().startswith("#") and re.search(r"\bpython3?\b", line):
                fail(f"{sfile.relative_to(ROOT)}:{idx} invokes python on router (must use BusyBox/POSIX tools only)")
    upd = (ROOT / "plugin/merlinray/scripts/mr_update.sh").read_text(encoding="utf-8")
    sh_inst = (ROOT / "sh/install.sh").read_text(encoding="utf-8")
    if "dgst -sha256 -verify" not in upd or "dgst -sha256 -verify" not in sh_inst:
        fail("mr_update.sh and sh/install.sh must verify RSA-2048 OpenSSL signatures before SHA-256 checks")
    if "mr_cmp_dotted_ver" not in upd or "cmp_dotted_ver" not in sh_inst:
        fail("A1: mr_update.sh and sh/install.sh must enforce POSIX awk dotted-numeric anti-rollback comparison")
    for lv in [f"1.0.{i})" for i in range(14)]:
        if lv not in upd or lv not in sh_inst:
            fail(f"A2: missing pinned legacy sha256sum.txt entry {lv} in mr_update.sh or sh/install.sh")
    if "mr_fetch_manifest" not in upd or "fetch_manifest" not in sh_inst:
        fail("A3: mr_update.sh and sh/install.sh must use CA-verified curl-only manifest fetcher")
    if re.search(r"mr_fetch_url\s+.*(version\.json|sha256sum\.txt|\.sig)", upd) or re.search(r"fetch_file\s+.*(version\.json|sha256sum\.txt|\.sig)", sh_inst):
        fail("A3: manifest or signature download must not call wget-fallback fetcher")
    if (
        "-p tcp --dport 853 -m set --match-set mr_whitelist dst -j RETURN" not in cfg
        or "-p udp --dport 853 -m set --match-set mr_whitelist dst -j RETURN" not in cfg
    ):
        fail("A4: mr_config.sh must place mr_whitelist RETURN rules before both tcp and udp 853 REJECT rules")
    chg = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8").split("## [1.0.13]", 1)[0]
    for kw in ("RSA-2048", "53", "853", "udp 443", "退避", "mr_active_state", "node_fp", "tmpfs", "Python", "online_ver > cur_ver", "14 条", "wget"):
        if kw not in chg:
            fail(f"A5: CHANGELOG.md closeout entry missing required item {kw!r}")
    st_sh = (ROOT / "plugin/merlinray/scripts/mr_status.sh").read_text(encoding="utf-8")
    if "mr_set mr_runtime_status" in st_sh:
        fail("mr_status.sh must write runtime status to tmpfs (/tmp) instead of DBus")
    if "/koolshare/bin/xray" in inst or "/koolshare/bin/chinadns-ng" in inst:
        fail("install.sh touches shared /koolshare/bin/ (must isolate in /koolshare/merlinray/bin/)")
    if "/koolshare/bin/xray" in uninst or "/koolshare/bin/chinadns-ng" in uninst:
        fail("uninstall.sh touches shared /koolshare/bin/ (must preserve third-party binaries)")
    if '-t "socks5://' in cfg:
        fail("mr_config.sh passes unsupported socks5:// upstream to chinadns-ng")
    if 'tcp://127.0.0.1#${MR_TRUST_DNS_PORT}?life=' not in cfg:
        fail("mr_config.sh missing ?life= TCP session lifetime parameter for ChinaDNS-NG")
    if "\n\t\t\t\t-o 2 \\" in cfg or " -o 2 " in cfg:
        fail("mr_config.sh hardcodes -o 2 timeout in chinadns-ng")
    if "mr_with_tx_lock do_watchdog" not in cfg or "mr_with_tx_lock do_nat" not in cfg:
        fail("mr_config.sh watchdog/nat must run inside the shared transaction lock (stop/watchdog overlap)")
    sub = (ROOT / "plugin/merlinray/scripts/mr_sub.sh").read_text(encoding="utf-8")
    if 'MR_TBL_COMMIT_STAGE="ver_stuck"' not in sub:
        fail("mr_commit_node_table_dbus must refuse publishing a new list while the old version key cannot be cleared")
    if "lr_allow_choices" in sub:
        fail("mr_sub.sh still uses cross-function global lr_allow_choices instead of pure S1 two-state mr_live_reconcile")
    refresh = sub.split("refresh_nodes_from_sources() {", 1)[-1].split("\n}", 1)[0]
    if ('if [ "$sync_live_rc" = 2 ]; then' not in refresh
            or '! mr_read_live_state "$lr_xpid" || return 1' not in refresh
            or 'mr_publish_choices_only "$work_tsv"' not in refresh):
        fail("Ambiguous runtime: cron must stop, manual sync may publish only the selection table")
    for hook, operation in (("do_watchdog", "watchdog_frontend"), ("do_nat", "apply_iptables")):
        body = cfg.split(hook + "() {", 1)[-1].split("\n}", 1)[0]
        if ("reconcile_background || bg_rc=$?" not in body or
                'if [ "$bg_rc" = 2 ] || mr_check_runtime_health; then' not in body or
                operation not in body or body.index(operation) > body.find("do_reload")):
            fail(hook + " must repair service without reloading a live unconfirmed node")
    if ("reconcile_live)" not in sub or "mr_live_reconcile || sync_live_rc=$?" not in refresh
            or "mr_live_reconcile || true" in refresh):
        fail("mr_sub.sh must reconcile lagging disk/DBus records against the live connection on background paths")
    node_bin = shutil.which("node")
    if node_bin and (ROOT / "tests/panel_recovery.cjs").is_file():
        pr = subprocess.run([node_bin, str(ROOT / "tests/panel_recovery.cjs")], capture_output=True, text=True)
        if pr.returncode != 0:
            fail(f"panel_recovery.cjs failed:\n{pr.stdout}\n{pr.stderr}")
    print("[PASS] Gate 2: Network NAT/ipset/dnsmasq/hook symmetry & private binary/PID isolation verified.")


def gate5_zero_ad_secret_deai() -> None:
    asp = (ROOT / "plugin/merlinray/webs/Module_merlinray.asp").read_text(encoding="utf-8")
    script_blocks = re.findall(r"<script[^>]*>(.*?)</script>", asp, flags=re.S | re.I)
    for sb in script_blocks:
        if re.search(r"https?://", sb, flags=re.I):
            fail("Module_merlinray.asp JavaScript contains external HTTP URL (zero telemetry/remote-ad rule violated)")

    hrefs = re.findall(r'href=["\'](https?://[^"\']+)["\']', asp, flags=re.I)
    allowed_hrefs = {"https://justmysocks.store"}
    if set(hrefs) - allowed_hrefs:
        fail(f"Module_merlinray.asp contains unauthorized external links: {set(hrefs) - allowed_hrefs}")

    banned_tokens = (
        "hq450", "fancyss", "sslinks", "nexitally", "nxboom", "nf.video",
        "123s.co", "36d.biz", "fanqiang.guide", "jasperyubo", "ilang.cn",
        "ilang.ai", "0009-0004-4540-8082", "eastsoft", "adsorgcn", "v2ray" + ".now",
        "伴生", "companion site", "companion-pages", "companion ",
    )
    secret_re = re.compile(r"(ghp_[A-Za-z0-9]{25,}|github_pat_[A-Za-z0-9_]{30,}|sk_live_[A-Za-z0-9]{20,}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----)")
    skip_dirs = {".git", "node_modules", "dist", ".build-work", ".astro"}

    for p in ROOT.rglob("*"):
        if not p.is_file() or any(part in skip_dirs for part in p.parts):
            continue
        if p.resolve() == Path(__file__).resolve():
            continue
        if p.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp", ".ico", ".woff", ".woff2", ".gz", ".zip", ".pdf"}:
            continue
        txt = p.read_text(encoding="utf-8", errors="ignore")
        low = txt.lower()
        for bt in banned_tokens:
            if bt in low:
                fail(f"Forbidden competitor/cross-account token {bt!r} found in {p.relative_to(ROOT)}")
        if secret_re.search(txt):
            fail(f"Potential secret/key material detected in {p.relative_to(ROOT)}")

        # DeAI & punctuation hard check on all user-facing docs, web pages, SVGs, and panel (including BOOK.md!)
        if p.suffix.lower() in {".md", ".astro", ".asp", ".html", ".svg", ".cff"}:
            for bad_char in ("\u2014", "\u2013", "\u300c", "\u300d"):
                if bad_char in txt:
                    fail(f"Forbidden punctuation {bad_char!r} found in {p.relative_to(ROOT)}")
        if p.suffix.lower() == ".svg":
            import xml.etree.ElementTree as ET
            try:
                ET.fromstring(txt)
            except Exception as exc:
                fail(f"Malformed XML in SVG {p.relative_to(ROOT)}: {exc}")

    print("[PASS] Gate 5: Zero remote ads, zero secrets, strict identity isolation, and 0 forbidden punctuation verified.")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--with-dist", action="store_true", help="Also verify built dist/*.tar.gz packages")
    args = ap.parse_args()
    gate1_softcenter_contract(args.with_dist)
    gate2_network_symmetry()
    gate5_zero_ad_secret_deai()


if __name__ == "__main__":
    main()
