#!/usr/bin/env bash
# Build 7-platform clean MerlinV2Ray offline tarballs (< 10MB each) from official upstream releases
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '\r\n ' < "${ROOT_DIR}/plugin/merlinray/version")"
OUT_DIR="${ROOT_DIR}/dist"
WORK_DIR="${ROOT_DIR}/.build-work"
XRAY_TAG="${XRAY_TAG:-v26.11.9}"
CDNS_TAG="${CDNS_TAG:-2025.08.09}"

rm -rf "${OUT_DIR}" "${WORK_DIR}"
mkdir -p "${OUT_DIR}" "${WORK_DIR}/bins" "${WORK_DIR}/rules"

echo ">>> [1/4] Building router-trimmed static Xray ${XRAY_TAG} binaries (armv5, armv7, arm64)..."
git clone --depth 1 --branch "${XRAY_TAG}" https://github.com/XTLS/Xray-core.git "${WORK_DIR}/xray-src"

# Keep core router client protocols & transports (dokodemo-door, socks, http, vless, vmess, shadowsocks, trojan, freedom, blackhole, dns, routing, reality, tls, tcp, udp, ws, grpc, splithttp/xhttp, httpupgrade, mkcp); drop heavy unused server/debug modules
cat > "${WORK_DIR}/xray-src/main/distro/all/all.go" <<'EOF'
package all

import (
	_ "github.com/xtls/xray-core/app/dispatcher"
	_ "github.com/xtls/xray-core/app/dns"
	_ "github.com/xtls/xray-core/app/dns/fakedns"
	_ "github.com/xtls/xray-core/app/log"
	_ "github.com/xtls/xray-core/app/policy"
	_ "github.com/xtls/xray-core/app/proxyman/inbound"
	_ "github.com/xtls/xray-core/app/proxyman/outbound"
	_ "github.com/xtls/xray-core/app/router"

	_ "github.com/xtls/xray-core/proxy/blackhole"
	_ "github.com/xtls/xray-core/proxy/dns"
	_ "github.com/xtls/xray-core/proxy/dokodemo"
	_ "github.com/xtls/xray-core/proxy/freedom"
	_ "github.com/xtls/xray-core/proxy/http"
	_ "github.com/xtls/xray-core/proxy/shadowsocks"
	_ "github.com/xtls/xray-core/proxy/shadowsocks_2022"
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
	_ "github.com/xtls/xray-core/transport/internet/headers/srtp"
	_ "github.com/xtls/xray-core/transport/internet/headers/tls"
	_ "github.com/xtls/xray-core/transport/internet/headers/utp"
	_ "github.com/xtls/xray-core/transport/internet/headers/wechat"
	_ "github.com/xtls/xray-core/transport/internet/headers/wireguard"

	_ "github.com/xtls/xray-core/main/json"
)
EOF

pushd "${WORK_DIR}/xray-src" >/dev/null
LDFLAGS="-s -w -buildid="
CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=5 go build -trimpath -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_armv5_raw" ./main
CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=7 go build -trimpath -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_armv7_raw" ./main
CGO_ENABLED=0 GOOS=linux GOARCH=arm64       go build -trimpath -ldflags="${LDFLAGS}" -o "${WORK_DIR}/bins/xray_arm64_raw" ./main
popd >/dev/null

for arch in armv5 armv7 arm64; do
	cp -f "${WORK_DIR}/bins/xray_${arch}_raw" "${WORK_DIR}/bins/xray_${arch}"
	if command -v upx >/dev/null 2>&1; then
		upx --best --lzma "${WORK_DIR}/bins/xray_${arch}" >/dev/null
		upx -t "${WORK_DIR}/bins/xray_${arch}" >/dev/null
	fi
done

echo ">>> [2/4] Downloading official static musl chinadns-ng ${CDNS_TAG} binaries..."
CDNS_BASE="https://github.com/zfl9/chinadns-ng/releases/download/${CDNS_TAG}"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@arm-linux-musleabi@generic+v5te+soft_float@fast+lto" -o "${WORK_DIR}/bins/cdns_armv5"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@arm-linux-musleabi@generic+v7a@fast+lto"            -o "${WORK_DIR}/bins/cdns_armv7"
curl -4fsSL "${CDNS_BASE}/chinadns-ng+wolfssl@aarch64-linux-musl@generic+v8a@fast+lto"            -o "${WORK_DIR}/bins/cdns_arm64"
chmod 0755 "${WORK_DIR}/bins/cdns_"*

echo ">>> [3/4] Refreshing gfwlist & chnroute rules..."
if curl -4fsSL --connect-timeout 10 "https://raw.githubusercontent.com/misakaio/chnroutes2/master/chnroutes.txt" -o "${WORK_DIR}/rules/chn_raw.txt" 2>/dev/null; then
	grep -Eo '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$' "${WORK_DIR}/rules/chn_raw.txt" > "${WORK_DIR}/rules/chnroute.txt"
else
	cp -f "${ROOT_DIR}/plugin/merlinray/rules/chnroute.txt" "${WORK_DIR}/rules/chnroute.txt"
fi

if curl -4fsSL --connect-timeout 10 "https://raw.githubusercontent.com/Loyalsoldier/v2ray-rules-dat/release/gfw.txt" -o "${WORK_DIR}/rules/gfw_raw.txt" 2>/dev/null; then
	grep -Eo '^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)+$' "${WORK_DIR}/rules/gfw_raw.txt" | sort -u > "${WORK_DIR}/rules/gfwlist.txt"
else
	cp -f "${ROOT_DIR}/plugin/merlinray/rules/gfwlist.txt" "${WORK_DIR}/rules/gfwlist.txt"
fi

echo ">>> [4/4] Packaging 7 platform offline tarballs..."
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

	find "${stage}" -type f \( -name "*.sh" -o -name "*.asp" -o -name "*.css" -o -name "version" -o -name ".arch" -o -name ".valid" \) -exec sed -i 's/\r$//' {} +
	chmod 0755 "${stage}/install.sh" "${stage}/uninstall.sh" "${stage}/bin/xray" "${stage}/bin/chinadns-ng" "${stage}/scripts/"*.sh
	chmod 0644 "${stage}/webs/Module_merlinray.asp" "${stage}/res/"* "${stage}/rules/"* "${stage}/version" "${stage}/.arch" "${stage}/.valid"

	tar --owner=0 --group=0 -czf "${OUT_DIR}/merlinray_${plat}.tar.gz" -C "${WORK_DIR}/stage_${plat}" merlinray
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

python3 - "${VERSION}" "${XRAY_TAG}" "${CDNS_TAG}" <<'PY'
import json, sys, hashlib
from pathlib import Path
ver, xtag, ctag = sys.argv[1], sys.argv[2], sys.argv[3]
pkgs = {}
for p in sorted(Path(".").glob("merlinray_*.tar.gz")):
    plat = p.name.removeprefix("merlinray_").removesuffix(".tar.gz")
    b = p.read_bytes()
    pkgs[plat] = {
        "filename": p.name,
        "bytes": len(b),
        "sha256": hashlib.sha256(b).hexdigest(),
        "md5": hashlib.md5(b).hexdigest(),
        "url": f"https://merlinv2ray.com/dl/v{ver}/{p.name}",
    }
Path("version.json").write_text(json.dumps({
    "name": "MerlinV2Ray",
    "module": "merlinray",
    "version": ver,
    "xray_core": xtag,
    "chinadns_ng": ctag,
    "packages": pkgs,
}, indent=2) + "\n", encoding="utf-8")
PY
popd >/dev/null

ls -lh "${OUT_DIR}"
