#!/usr/bin/env bash
# Build 7-platform clean MerlinV2Ray offline tarballs (< 10MB each)
# - Linux 4.1 / 4.4 / 4.19 / 5.4 platforms (hnd, hnd_v8, qca, mtk, ipq32, ipq64): Xray-core v26.11.9
# - Legacy Linux 2.6.36 platform (arm): Xray-core v25.1.30 compiled with Go 1.23 (official Linux 2.6.32+ ABI support)
# - Deterministic RSA-2048 SHA-256 signing of sha256sum.txt and version.json when signing key is supplied
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '\r\n ' < "${ROOT_DIR}/plugin/merlinray/version")"
OUT_DIR="${ROOT_DIR}/dist"
WORK_DIR="${ROOT_DIR}/.build-work"
XRAY_MODERN_TAG="${XRAY_MODERN_TAG:-v26.11.9}"
XRAY_LEGACY26_TAG="${XRAY_LEGACY26_TAG:-v25.1.30}"
CDNS_TAG="${CDNS_TAG:-2025.08.09}"
SOURCE_EPOCH="${SOURCE_DATE_EPOCH:-1797465600}"
REFRESH_RULES="0"
if [ "${1:-}" = "--refresh-rules" ]; then
	REFRESH_RULES="1"
fi

mr_safe_rm_rf() {
	for _rm_p in "$@"; do
		if [ -z "${_rm_p}" ] || [ "${_rm_p}" = "/" ]; then
			echo "[ABORT] Refusing invalid rm -rf target: ${_rm_p}" >&2
			return 1
		fi
		if [ "${MERLIN_ENFORCE_LAB_PREFIX:-0}" = "1" ]; then
			case "${_rm_p}" in
				/root/merlin-1015*) ;;
				*)
					echo "[ABORT] Lab mount safety forbids rm -rf outside /root/merlin-1015*: ${_rm_p}" >&2
					return 1
					;;
			esac
		fi
		if [ -r /proc/self/mountinfo ] && awk -v p="${_rm_p}" '$5 == p || index($5, p "/") == 1 {f=1} END {exit !f}' /proc/self/mountinfo; then
			echo "[ABORT] Active mountpoint still attached under ${_rm_p}; refusing rm -rf!" >&2
			return 1
		fi
		echo "[rm -rf] ${_rm_p}"
		rm -rf -- "${_rm_p}"
	done
}

mr_safe_rm_rf "${OUT_DIR}" "${WORK_DIR}"
mkdir -p "${OUT_DIR}" "${WORK_DIR}/bins" "${WORK_DIR}/rules"

LDFLAGS="-s -w -buildid="

echo ">>> [1/5] Building Go 1.23 Linux-2.6.36-compatible static Xray ${XRAY_LEGACY26_TAG} for arm (armv5)..."
git clone --depth 1 --branch "${XRAY_LEGACY26_TAG}" https://github.com/XTLS/Xray-core.git "${WORK_DIR}/xray-legacy26"
cat > "${WORK_DIR}/xray-legacy26/main/distro/all/all.go" <<'EOF'
package all

import (
	_ "github.com/xtls/xray-core/app/dispatcher"
	_ "github.com/xtls/xray-core/app/proxyman/inbound"
	_ "github.com/xtls/xray-core/app/proxyman/outbound"

	_ "github.com/xtls/xray-core/app/dns"
	_ "github.com/xtls/xray-core/app/dns/fakedns"
	_ "github.com/xtls/xray-core/app/log"
	_ "github.com/xtls/xray-core/app/policy"
	_ "github.com/xtls/xray-core/app/router"
	_ "github.com/xtls/xray-core/app/stats"

	_ "github.com/xtls/xray-core/transport/internet/tagged/taggedimpl"

	_ "github.com/xtls/xray-core/proxy/blackhole"
	_ "github.com/xtls/xray-core/proxy/dns"
	_ "github.com/xtls/xray-core/proxy/dokodemo"
	_ "github.com/xtls/xray-core/proxy/freedom"
	_ "github.com/xtls/xray-core/proxy/http"
	_ "github.com/xtls/xray-core/proxy/loopback"
	_ "github.com/xtls/xray-core/proxy/shadowsocks"
	_ "github.com/xtls/xray-core/proxy/socks"
	_ "github.com/xtls/xray-core/proxy/trojan"
	_ "github.com/xtls/xray-core/proxy/vless/inbound"
	_ "github.com/xtls/xray-core/proxy/vless/outbound"
	_ "github.com/xtls/xray-core/proxy/vmess/inbound"
	_ "github.com/xtls/xray-core/proxy/vmess/outbound"

	_ "github.com/xtls/xray-core/transport/internet/grpc"
	_ "github.com/xtls/xray-core/transport/internet/httpupgrade"
	_ "github.com/xtls/xray-core/transport/internet/kcp"
	_ "github.com/xtls/xray-core/transport/internet/reality"
	_ "github.com/xtls/xray-core/transport/internet/splithttp"
	_ "github.com/xtls/xray-core/transport/internet/tcp"
	_ "github.com/xtls/xray-core/transport/internet/tls"
	_ "github.com/xtls/xray-core/transport/internet/udp"
	_ "github.com/xtls/xray-core/transport/internet/websocket"

	_ "github.com/xtls/xray-core/transport/internet/headers/http"
	_ "github.com/xtls/xray-core/transport/internet/headers/noop"

	_ "github.com/xtls/xray-core/main/json"
	_ "github.com/xtls/xray-core/main/confloader/external"
)
EOF

pushd "${WORK_DIR}/xray-legacy26" >/dev/null
GOTOOLCHAIN=local CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=5 go build -trimpath -buildvcs=false -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_armv5_raw" ./main
popd >/dev/null

echo ">>> [2/5] Building modern static Xray ${XRAY_MODERN_TAG} for Linux 4.x/5.4 platforms (armv7, arm64)..."
git clone --depth 1 --branch "${XRAY_MODERN_TAG}" https://github.com/XTLS/Xray-core.git "${WORK_DIR}/xray-modern"
cat > "${WORK_DIR}/xray-modern/main/distro/all/all.go" <<'EOF'
package all

import (
	_ "github.com/xtls/xray-core/app/dispatcher"
	_ "github.com/xtls/xray-core/app/proxyman/inbound"
	_ "github.com/xtls/xray-core/app/proxyman/outbound"

	_ "github.com/xtls/xray-core/app/dns"
	_ "github.com/xtls/xray-core/app/dns/fakedns"
	_ "github.com/xtls/xray-core/app/geodata"
	_ "github.com/xtls/xray-core/app/log"
	_ "github.com/xtls/xray-core/app/policy"
	_ "github.com/xtls/xray-core/app/router"
	_ "github.com/xtls/xray-core/app/stats"

	_ "github.com/xtls/xray-core/transport/internet/tagged/taggedimpl"

	_ "github.com/xtls/xray-core/proxy/blackhole"
	_ "github.com/xtls/xray-core/proxy/dns"
	_ "github.com/xtls/xray-core/proxy/dokodemo"
	_ "github.com/xtls/xray-core/proxy/freedom"
	_ "github.com/xtls/xray-core/proxy/http"
	_ "github.com/xtls/xray-core/proxy/loopback"
	_ "github.com/xtls/xray-core/proxy/shadowsocks"
	_ "github.com/xtls/xray-core/proxy/socks"
	_ "github.com/xtls/xray-core/proxy/trojan"
	_ "github.com/xtls/xray-core/proxy/vless/inbound"
	_ "github.com/xtls/xray-core/proxy/vless/outbound"
	_ "github.com/xtls/xray-core/proxy/vmess/inbound"
	_ "github.com/xtls/xray-core/proxy/vmess/outbound"

	_ "github.com/xtls/xray-core/transport/internet/grpc"
	_ "github.com/xtls/xray-core/transport/internet/httpupgrade"
	_ "github.com/xtls/xray-core/transport/internet/kcp"
	_ "github.com/xtls/xray-core/transport/internet/reality"
	_ "github.com/xtls/xray-core/transport/internet/splithttp"
	_ "github.com/xtls/xray-core/transport/internet/tcp"
	_ "github.com/xtls/xray-core/transport/internet/tls"
	_ "github.com/xtls/xray-core/transport/internet/udp"
	_ "github.com/xtls/xray-core/transport/internet/websocket"

	_ "github.com/xtls/xray-core/transport/internet/headers/http"
	_ "github.com/xtls/xray-core/transport/internet/headers/noop"

	_ "github.com/xtls/xray-core/main/json"
	_ "github.com/xtls/xray-core/main/confloader/external"
)
EOF

pushd "${WORK_DIR}/xray-modern" >/dev/null
GOTOOLCHAIN=auto CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=7 go build -trimpath -buildvcs=false -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_armv7_raw" ./main
GOTOOLCHAIN=auto CGO_ENABLED=0 GOOS=linux GOARCH=arm64       go build -trimpath -buildvcs=false -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_arm64_raw" ./main
popd >/dev/null

for arch in armv5 armv7 arm64; do
	cp -f "${WORK_DIR}/bins/xray_${arch}_raw" "${WORK_DIR}/bins/xray_${arch}"
	chmod 0755 "${WORK_DIR}/bins/xray_${arch}"
	touch -h -d "@${SOURCE_EPOCH}" "${WORK_DIR}/bins/xray_${arch}"
	if command -v upx >/dev/null 2>&1; then
		upx --best --lzma "${WORK_DIR}/bins/xray_${arch}" >/dev/null
		upx -t "${WORK_DIR}/bins/xray_${arch}" >/dev/null
		touch -h -d "@${SOURCE_EPOCH}" "${WORK_DIR}/bins/xray_${arch}"
	fi
done

echo ">>> [3/5] Downloading official static musl chinadns-ng ${CDNS_TAG} binaries..."
CDNS_BASE="https://github.com/zfl9/chinadns-ng/releases/download/${CDNS_TAG}"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@arm-linux-musleabi@generic+v5te+soft_float@fast+lto" -o "${WORK_DIR}/bins/cdns_armv5"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@arm-linux-musleabi@generic+v7a@fast+lto"            -o "${WORK_DIR}/bins/cdns_armv7"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@aarch64-linux-musl@generic+v8a@fast+lto"            -o "${WORK_DIR}/bins/cdns_arm64"
chmod 0755 "${WORK_DIR}/bins/cdns_"*

echo ">>> [4/5] Preparing gfwlist & chnroute rules snapshot..."
if [ "${REFRESH_RULES}" = "1" ]; then
	curl -4fsSL --connect-timeout 10 "https://raw.githubusercontent.com/misakaio/chnroutes2/master/chnroutes.txt" -o "${WORK_DIR}/rules/chn_raw.txt"
	grep -Eo '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$' "${WORK_DIR}/rules/chn_raw.txt" > "${ROOT_DIR}/plugin/merlinray/rules/chnroute.txt"
	curl -4fsSL --connect-timeout 10 "https://raw.githubusercontent.com/Loyalsoldier/v2ray-rules-dat/release/gfw.txt" -o "${WORK_DIR}/rules/gfw_raw.txt"
	grep -Eo '^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)+$' "${WORK_DIR}/rules/gfw_raw.txt" | LC_ALL=C sort -u > "${ROOT_DIR}/plugin/merlinray/rules/gfwlist.txt"
fi
cp -f "${ROOT_DIR}/plugin/merlinray/rules/chnroute.txt" "${WORK_DIR}/rules/chnroute.txt"
cp -f "${ROOT_DIR}/plugin/merlinray/rules/gfwlist.txt" "${WORK_DIR}/rules/gfwlist.txt"

echo ">>> [5/5] Packaging 7 platform offline tarballs..."
pack_platform() {
	local plat="$1" bin_arch="$2" valid_tags="$3"
	local stage="${WORK_DIR}/stage_${plat}/merlinray"
	mr_safe_rm_rf "${WORK_DIR}/stage_${plat}"
	mkdir -p "${stage}/bin" "${stage}/rules"
	cp -R "${ROOT_DIR}/plugin/merlinray/scripts" "${stage}/"
	cp -R "${ROOT_DIR}/plugin/merlinray/webs" "${stage}/"
	cp -R "${ROOT_DIR}/plugin/merlinray/res" "${stage}/"
	cp -f "${ROOT_DIR}/plugin/merlinray/install.sh" "${stage}/install.sh"
	cp -f "${ROOT_DIR}/plugin/merlinray/uninstall.sh" "${stage}/uninstall.sh"
	cp -f "${ROOT_DIR}/plugin/merlinray/version" "${stage}/version"

	printf '%s\n' "${plat}" > "${stage}/.arch"
	printf '%s\n' "${valid_tags}" > "${stage}/.valid"

	cp -f "${WORK_DIR}/bins/xray_${bin_arch}" "${stage}/bin/xray"
	cp -f "${WORK_DIR}/bins/cdns_${bin_arch}" "${stage}/bin/chinadns-ng"
	cp -f "${WORK_DIR}/rules/gfwlist.txt" "${stage}/rules/gfwlist.txt"
	cp -f "${WORK_DIR}/rules/chnroute.txt" "${stage}/rules/chnroute.txt"

	find "${stage}" -type f \( -name "*.sh" -o -name "*.asp" -o -name "*.css" -o -name "*.pem" -o -name "*.txt" -o -name "version" -o -name ".arch" -o -name ".valid" \) -exec sed -i 's/\r$//' {} +
	chmod 0755 "${stage}" "${stage}/bin" "${stage}/rules" "${stage}/scripts" "${stage}/webs" "${stage}/res"
	chmod 0755 "${stage}/install.sh" "${stage}/uninstall.sh" "${stage}/bin/xray" "${stage}/bin/chinadns-ng" "${stage}/scripts/"*.sh
	chmod 0644 "${stage}/webs/Module_merlinray.asp" "${stage}/res/"* "${stage}/rules/"* "${stage}/version" "${stage}/.arch" "${stage}/.valid"
	find "${WORK_DIR}/stage_${plat}" -exec touch -h -d "@${SOURCE_EPOCH}" {} +

	LC_ALL=C tar \
		--sort=name \
		--mtime="@${SOURCE_EPOCH}" \
		--owner=0 --group=0 --numeric-owner \
		-cf - -C "${WORK_DIR}/stage_${plat}" merlinray \
		| gzip -n -9 > "${OUT_DIR}/merlinray_${plat}.tar.gz"
}

pack_platform "arm"    "armv5" "arm arm384"
pack_platform "hnd"    "armv7" "hnd"
pack_platform "hnd_v8" "arm64" "hnd_v8 hnd"
pack_platform "qca"    "armv7" "qca"
pack_platform "mtk"    "arm64" "mtk"
pack_platform "ipq32"  "armv7" "ipq32"
pack_platform "ipq64"  "arm64" "ipq64"

pushd "${OUT_DIR}" >/dev/null
sha256sum merlinray_*.tar.gz > sha256sum.txt
md5sum merlinray_*.tar.gz > md5sum.txt

python3 - "${VERSION}" "${XRAY_MODERN_TAG}" "${XRAY_LEGACY26_TAG}" "${CDNS_TAG}" <<'PY'
import json, sys, hashlib
from pathlib import Path
ver, xmod, xleg, ctag = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
pkgs = {}
for p in sorted(Path(".").glob("merlinray_*.tar.gz")):
    plat = p.name.removeprefix("merlinray_").removesuffix(".tar.gz")
    b = p.read_bytes()
    pkgs[plat] = {
        "filename": p.name,
        "bytes": len(b),
        "mib": round(len(b) / 1048576, 2),
        "xray_core": xleg if plat == "arm" else xmod,
        "go_min_kernel": "2.6.32+" if plat == "arm" else "3.2+",
        "sha256": hashlib.sha256(b).hexdigest(),
        "md5": hashlib.md5(b).hexdigest(),
        "url": f"https://merlinv2ray.com/dl/v{ver}/{p.name}",
    }
Path("version.json").write_text(json.dumps({
    "name": "MerlinV2Ray",
    "module": "merlinray",
    "version": ver,
    "xray_core": xmod,
    "xray_core_legacy_arm": xleg,
    "chinadns_ng": ctag,
    "packages": pkgs,
}, indent=2) + "\n", encoding="utf-8")

import math, re
mibs = [p["mib"] for p in pkgs.values()]
min_mib, max_mib = min(mibs), max(mibs)
rec_mib = max(15, int(math.ceil(max_mib * 2.0)))
repo_root = Path("..")

# Sync data/release_manifest.json directly from dist/version.json
manifest_dst = repo_root / "data/release_manifest.json"
if manifest_dst.parent.is_dir():
    manifest_dst.write_text(Path("version.json").read_text(encoding="utf-8").replace("\r\n", "\n"), encoding="utf-8")

# Sync data/field_guides.json exact 7-package MiB & byte table directly from dist
fg_path = repo_root / "data/field_guides.json"
if fg_path.is_file():
    fg_obj = json.loads(fg_path.read_text(encoding="utf-8"))
    g_raw = fg_obj.get("guides", {})
    g_iter = g_raw.values() if isinstance(g_raw, dict) else g_raw
    for guide in g_iter:
        if not isinstance(guide, dict):
            continue
        for key in ("checklistRowsZh", "checklistRowsEn"):
            for row in guide.get(key, []):
                if isinstance(row, list) and len(row) >= 3 and str(row[0]).startswith("merlinray_") and str(row[0]).endswith(".tar.gz"):
                    pl = str(row[0]).removeprefix("merlinray_").removesuffix(".tar.gz")
                    if pl in pkgs:
                        row[2] = f"{pkgs[pl]['mib']:.2f} MiB ({pkgs[pl]['bytes']:,} B)"
    fg_path.write_text(json.dumps(fg_obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

# A5: Auto-generate RELEASE_NOTES.md 7-package byte counts, MiB values, MiB range, and recommended JFFS MiB directly from dist
rn_path = repo_root / "RELEASE_NOTES.md"
if rn_path.is_file():
    rn_txt = rn_path.read_text(encoding="utf-8")
    rn_txt = re.sub(
        r"### 7 大平台离线安装包（单包 `[0-9.]+ ~ [0-9.]+ MiB`，建议可用 JFFS `>= [0-9]+ MiB`）",
        f"### 7 大平台离线安装包（单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB`，建议可用 JFFS `>= {rec_mib} MiB`）",
        rn_txt,
    )
    for plat, meta in pkgs.items():
        fname = re.escape(meta["filename"])
        rn_txt = re.sub(
            rf"(- `{fname}` \()`[0-9.]+ MiB`, `[0-9,]+ B`(\))",
            rf"\g<1>`{meta['mib']:.2f} MiB`, `{meta['bytes']:,} B`\g<2>",
            rn_txt,
        )
    rn_path.write_text(rn_txt.replace("\r\n", "\n"), encoding="utf-8")

# B5: Auto-generate README.md and README.en.md FAQ4 marked sections (and intro range) directly from dist
rm_zh_path = repo_root / "README.md"
if rm_zh_path.is_file():
    zh_txt = rm_zh_path.read_text(encoding="utf-8")
    zh_faq4 = (
        "<!-- FAQ4_DIST_SIZE_START -->\n"
        f"MerlinV2Ray 七大平台单包体积约为 `{min_mib:.2f} ~ {max_mib:.2f} MiB`，安装脚本自带 JFFS 空间动态核算预检。"
        f"考虑到升级事务需先建立校验快照再原子替换旧二进制，建议保留不少于 `{rec_mib} MiB` 可用空间。"
        "若老机型（如部分 `RT-AX56U` 早期固件）`/jffs` 剩余不足，可在软件中心卸载不再使用的闲置大体积插件后再安装。\n"
        "<!-- FAQ4_DIST_SIZE_END -->"
    )
    zh_txt, n_zh = re.subn(
        r"<!-- FAQ4_DIST_SIZE_START -->.*?<!-- FAQ4_DIST_SIZE_END -->",
        zh_faq4,
        zh_txt,
        flags=re.S,
    )
    if n_zh != 1:
        sys.exit("README.md missing FAQ4_DIST_SIZE_START/END markers")
    zh_txt = re.sub(r"单包 `[0-9.]+ ~ [0-9.]+ MiB` 轻量落地", f"单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB` 轻量落地", zh_txt)
    zh_txt, n_zh_pre = re.subn(
        r"不少于 \*\*`[0-9]+ MiB`\*\*（单包 `[0-9.]+ ~ [0-9.]+ MiB`，余量用于升级前完整快照校验）",
        f"不少于 **`{rec_mib} MiB`**（单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB`，余量用于升级前完整快照校验）",
        zh_txt,
    )
    if n_zh_pre != 1:
        sys.exit("README.md missing prerequisite MiB range line")
    rm_zh_path.write_text(zh_txt.replace("\r\n", "\n"), encoding="utf-8")

rm_en_path = repo_root / "README.en.md"
if rm_en_path.is_file():
    en_txt = rm_en_path.read_text(encoding="utf-8")
    en_faq4 = (
        "<!-- FAQ4_DIST_SIZE_START -->\n"
        f"MerlinV2Ray offline packages range from `{min_mib:.2f} ~ {max_mib:.2f} MiB` across all 7 platforms, and the installer performs a dynamic pre-flight JFFS headroom check before modifying files. "
        f"Because transactional upgrades stage a verified backup snapshot before atomic replacement, keeping at least `{rec_mib} MiB` of free `/jffs` space is recommended. "
        "On older routers with tight flash partitions, uninstall unused large plugins in Software Center before installing.\n"
        "<!-- FAQ4_DIST_SIZE_END -->"
    )
    en_txt, n_en = re.subn(
        r"<!-- FAQ4_DIST_SIZE_START -->.*?<!-- FAQ4_DIST_SIZE_END -->",
        en_faq4,
        en_txt,
        flags=re.S,
    )
    if n_en != 1:
        sys.exit("README.en.md missing FAQ4_DIST_SIZE_START/END markers")
    en_txt = re.sub(r"compact `[0-9.]+ ~ [0-9.]+ MiB` offline archives", f"compact `{min_mib:.2f} ~ {max_mib:.2f} MiB` offline archives", en_txt)
    en_txt, n_en_pre = re.subn(
        r"at least \*\*`[0-9]+ MiB`\*\* free `/jffs` space \(`[0-9.]+ ~ [0-9.]+ MiB` tarball plus backup snapshot headroom\)",
        f"at least **`{rec_mib} MiB`** free `/jffs` space (`{min_mib:.2f} ~ {max_mib:.2f} MiB` tarball plus backup snapshot headroom)",
        en_txt,
    )
    if n_en_pre != 1:
        sys.exit("README.en.md missing prerequisite MiB range line")
    rm_en_path.write_text(en_txt.replace("\r\n", "\n"), encoding="utf-8")

copy_ts_path = repo_root / "site/src/data/copy.ts"
if copy_ts_path.is_file():
    cp_txt = copy_ts_path.read_text(encoding="utf-8")
    cp_txt, nc1 = re.subn(r"[0-9]+\.[0-9]+ 至 [0-9]+\.[0-9]+ MiB", f"{min_mib:.2f} 至 {max_mib:.2f} MiB", cp_txt)
    cp_txt, nc2 = re.subn(r"[0-9]+\.[0-9]+~[0-9]+\.[0-9]+ MiB", f"{min_mib:.2f}~{max_mib:.2f} MiB", cp_txt)
    cp_txt, nc3 = re.subn(r"Upload [0-9]+\.[0-9]+-[0-9]+\.[0-9]+ MiB offline packages", f"Upload {min_mib:.2f}-{max_mib:.2f} MiB offline packages", cp_txt)
    cp_txt, nc4 = re.subn(r"[0-9]+\.[0-9]+ to [0-9]+\.[0-9]+ MiB", f"{min_mib:.2f} to {max_mib:.2f} MiB", cp_txt)
    if (nc1, nc2, nc3, nc4) != (3, 2, 1, 2):
        sys.exit(f"site/src/data/copy.ts MiB range replacement count mismatch: {(nc1, nc2, nc3, nc4)}")
    copy_ts_path.write_text(cp_txt.replace("\r\n", "\n"), encoding="utf-8")
PY

SIGN_KEY_TMP=""
SIGN_KEY_PATH="${MERLINV2RAY_SIGNING_KEY:-}"
if [ -z "${SIGN_KEY_PATH}" ] && [ -n "${MERLINV2RAY_RELEASE_PRIVKEY_B64:-}" ]; then
	mkdir -p "${TMPDIR:-/tmp}"
	SIGN_KEY_TMP="$(mktemp "${TMPDIR:-/tmp}/mr-sign.XXXXXX")"
	chmod 0600 "${SIGN_KEY_TMP}"
	printf '%s' "${MERLINV2RAY_RELEASE_PRIVKEY_B64}" | base64 -d > "${SIGN_KEY_TMP}"
	SIGN_KEY_PATH="${SIGN_KEY_TMP}"
fi
if [ -n "${SIGN_KEY_PATH}" ] && [ -s "${SIGN_KEY_PATH}" ]; then
	PUBKEY_PEM="${ROOT_DIR}/plugin/merlinray/res/release-pubkey.pem"
	for mfile in sha256sum.txt version.json; do
		openssl dgst -sha256 -sign "${SIGN_KEY_PATH}" -out "${mfile}.sig.bin" "${mfile}"
		openssl dgst -sha256 -verify "${PUBKEY_PEM}" -signature "${mfile}.sig.bin" "${mfile}" >/dev/null
		openssl base64 -A -in "${mfile}.sig.bin" > "${mfile}.sig"
		printf '\n' >> "${mfile}.sig"
		rm -f "${mfile}.sig.bin"
	done
	cp -f sha256sum.txt.sig "${ROOT_DIR}/data/sha256sum.txt.sig"
	cp -f version.json.sig "${ROOT_DIR}/data/version.json.sig"
	echo ">>> [Signed] Verified deterministic RSA-2048 signatures: sha256sum.txt.sig & version.json.sig"
fi
[ -n "${SIGN_KEY_TMP}" ] && rm -f "${SIGN_KEY_TMP}"
popd >/dev/null

ls -lh "${OUT_DIR}"
