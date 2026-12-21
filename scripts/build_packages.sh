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

rm -rf "${OUT_DIR}" "${WORK_DIR}"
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
	rm -rf "${WORK_DIR}/stage_${plat}"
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

# A5: Auto-generate RELEASE_NOTES.md 7-package byte counts, MiB values, and MiB range directly from built dist artifacts
rn_path = Path("..") / "RELEASE_NOTES.md"
if rn_path.is_file():
    import re
    rn_txt = rn_path.read_text(encoding="utf-8")
    mibs = [p["mib"] for p in pkgs.values()]
    min_mib, max_mib = min(mibs), max(mibs)
    rn_txt = re.sub(
        r"### 7 大平台离线安装包（单包 `[0-9.]+ ~ [0-9.]+ MiB`",
        f"### 7 大平台离线安装包（单包 `{min_mib:.2f} ~ {max_mib:.2f} MiB`",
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
PY

SIGN_KEY_TMP=""
SIGN_KEY_PATH="${MERLINV2RAY_SIGNING_KEY:-}"
if [ -z "${SIGN_KEY_PATH}" ] && [ -n "${MERLINV2RAY_RELEASE_PRIVKEY_B64:-}" ]; then
	SIGN_KEY_TMP="$(mktemp)"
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
	echo ">>> [Signed] Verified deterministic RSA-2048 signatures: sha256sum.txt.sig & version.json.sig"
fi
[ -n "${SIGN_KEY_TMP}" ] && rm -f "${SIGN_KEY_TMP}"
popd >/dev/null

ls -lh "${OUT_DIR}"
