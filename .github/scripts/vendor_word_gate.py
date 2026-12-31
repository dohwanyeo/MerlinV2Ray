#!/usr/bin/env python3
"""Allowlist-scoped vendor-name and model-identifier leak gate (S-9 expanded scope, zero plaintext echo)."""
from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
BINARY_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp", ".ico", ".woff", ".woff2", ".gz", ".zip", ".pdf"}
SCAN_EXACT_FILES = {"install.sh"}
SCAN_PREFIXES = (
    ".github/",
    "site/worker/",
    "site/api-worker/",
    "scripts/",
    "sh/",
    "plugin/",
    "docs/",
    "data/",
    "i18n/",
)
# S-9 / N-1: Pre-existing BYOK product copy exclusions (newly added PR diff lines on text exclusions are still scanned below!)
SEALED_BYOK_EXCLUSIONS: set[str] = set()


def collect_words() -> list[tuple[int, str]]:
    words: list[tuple[int, str]] = []
    for idx in range(1, 31):
        val = os.environ.get(f"VENDOR_WORD_{idx}", "").strip()
        if val:
            words.append((idx, val))
    return words


def scan_text(source_label: str, text: str, words: list[tuple[int, str]], is_robots: bool = False) -> list[tuple[str, int, int]]:
    hits: list[tuple[str, int, int]] = []
    for lineno, line in enumerate(text.splitlines(), start=1):
        if is_robots and line.lstrip().lower().startswith("user-agent:"):
            continue
        low = line.lower()
        for idx, w in words:
            if w.lower() in low:
                hits.append((source_label, lineno, idx))
    return hits


def main() -> int:
    words = collect_words()
    if not words:
        print("skipped: VENDOR_WORD secrets not available in this context (fork PR).")
        return 0

    for _, w in words:
        for part in w.splitlines():
            s = part.strip()
            if s:
                print(f"::add-mask::{s}", flush=True)

    hits: list[tuple[str, int, int]] = []
    scanned_files = 0

    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        if any(part in {".git", "node_modules", ".wrangler", ".astro", "dist"} for part in p.parts):
            continue
        if p.suffix.lower() in BINARY_SUFFIXES:
            continue
        rel = p.relative_to(ROOT).as_posix()
        if rel in SEALED_BYOK_EXCLUSIONS:
            continue
        if rel not in SCAN_EXACT_FILES and not any(rel.startswith(pref) for pref in SCAN_PREFIXES):
            continue
        scanned_files += 1
        txt = p.read_text(encoding="utf-8", errors="ignore")
        hits.extend(scan_text(rel, txt, words, is_robots=(p.name.lower() == "robots.txt")))

    base_ref = os.environ.get("GITHUB_BASE_REF", "").strip()
    git_range = ["-1"]
    if base_ref:
        chk = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--verify", f"origin/{base_ref}"], capture_output=True, text=True)
        if chk.returncode == 0:
            git_range = [f"origin/{base_ref}..HEAD"]
            # Even for pre-existing BYOK text files, scan any newly added lines in a PR diff!
            byok_text_targets = [f for f in sorted(SEALED_BYOK_EXCLUSIONS) if not f.endswith(".svg") and (ROOT / f).is_file()]
            if byok_text_targets:
                diff_proc = subprocess.run(
                    ["git", "-C", str(ROOT), "diff", "-U0", f"origin/{base_ref}...HEAD", "--", *byok_text_targets],
                    capture_output=True,
                    text=True,
                )
                if diff_proc.returncode == 0 and diff_proc.stdout:
                    added_lines = "\n".join(
                        ln[1:] for ln in diff_proc.stdout.splitlines() if ln.startswith("+") and not ln.startswith("+++")
                    )
                    hits.extend(scan_text("byok_exclusion_added_diff", added_lines, words))

    log_proc = subprocess.run(["git", "-C", str(ROOT), "log", *git_range, "--format=%B"], capture_output=True, text=True)
    if log_proc.returncode == 0 and log_proc.stdout:
        hits.extend(scan_text("git_commit_messages", log_proc.stdout, words))

    pr_title = os.environ.get("PR_TITLE", "")
    if pr_title:
        hits.extend(scan_text("pull_request_title", pr_title, words))

    pr_body = os.environ.get("PR_BODY", "")
    if pr_body:
        hits.extend(scan_text("pull_request_body", pr_body, words))

    if hits:
        for src, lineno, idx in hits:
            print(f"[VENDOR-GATE-HIT] file={src} line={lineno} word_index={idx}", file=sys.stderr)
        return 1

    print(f"[PASS] vendor_word_gate: 0 hits across {scanned_files} allowlist files and git/PR metadata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
