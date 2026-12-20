#!/usr/bin/env python3
"""MerlinV2Ray static & archive verification gates (Gates 1, 2, and 5)."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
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
        for plat in PLATFORMS:
            tar_path = dist / f"merlinray_{plat}.tar.gz"
            if not tar_path.exists():
                fail(f"Missing built archive: {tar_path}")
            size = tar_path.stat().st_size
            if size >= 10 * 1024 * 1024:
                fail(f"{tar_path.name} exceeds 10MB budget: {size} bytes")
            if plat not in vjson.get("packages", {}):
                fail(f"version.json missing platform {plat}")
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
    print("[PASS] Gate 1: SoftCenter offline installer contract & dual anti-block rules verified.")


def gate2_network_symmetry() -> None:
    cfg = (ROOT / "plugin/merlinray/scripts/mr_config.sh").read_text(encoding="utf-8")
    inst = (ROOT / "plugin/merlinray/install.sh").read_text(encoding="utf-8")
    uninst = (ROOT / "plugin/merlinray/uninstall.sh").read_text(encoding="utf-8")
    for token in ("MERLINRAY", "mr_whitelist", "mr_blacklist", "mr_gfwlist", "mr_chnroute", "MERLINRAY_HOOK", "mr_sub_sync", "mr_watchdog"):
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
    if "reconcile_live)" not in sub or "mr_live_reconcile || true" not in sub:
        fail("mr_sub.sh must reconcile lagging disk/DBus records against the live connection on background paths")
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
