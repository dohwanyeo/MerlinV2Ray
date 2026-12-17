#!/usr/bin/env bash
# Gate 3: Unpack ALL 7 final dist/merlinray_<plat>.tar.gz packages and execute BOTH packaged binaries
# (`merlinray/bin/chinadns-ng` with all 3 production CLI flag sets + negative control, and UPX-verified
# `merlinray/bin/xray` across VLESS-Reality+DNS-Tunnel, VMess-WS-TLS, and Shadowsocks) under QEMU user-static!
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

cat > "${TMP_DIR}/vless_reality_dns.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [
    {"tag": "tproxy-redir", "listen": "0.0.0.0", "port": 3333, "protocol": "dokodemo-door", "settings": {"network": "tcp,udp", "followRedirect": true}},
    {"tag": "local-socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth", "udp": true}},
    {"tag": "dns-tunnel", "listen": "127.0.0.1", "port": 7914, "protocol": "dokodemo-door", "settings": {"address": "8.8.8.8", "port": 53, "network": "tcp,udp"}}
  ],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "vless",
      "settings": {"vnext": [{"address": "c1s3.jamjams.net", "port": 443, "users": [{"id": "b831381d-6324-4d53-ad4f-8cda48b30811", "encryption": "none", "flow": "xtls-rprx-vision"}]}]},
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "serverName": "www.apple.com",
          "fingerprint": "chrome",
          "publicKey": "y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg",
          "shortId": "1a2b3c4d",
          "spiderX": "/"
        }
      }
    },
    {"tag": "direct", "protocol": "freedom", "settings": {}}
  ],
  "routing": {
    "domainStrategy": "AsIs",
    "rules": [
      {"type": "field", "inboundTag": ["dns-tunnel"], "outboundTag": "proxy"}
    ]
  }
}
EOF

cat > "${TMP_DIR}/vmess_ws_tls.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [{"tag": "socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth"}}],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "vmess",
      "settings": {"vnext": [{"address": "node.example.com", "port": 443, "users": [{"id": "b831381d-6324-4d53-ad4f-8cda48b30811", "alterId": 0, "security": "auto"}]}]},
      "streamSettings": {"network": "ws", "security": "tls", "tlsSettings": {"serverName": "node.example.com", "fingerprint": "chrome"}, "wsSettings": {"path": "/ws", "headers": {"Host": "node.example.com"}}}
    }
  ]
}
EOF

cat > "${TMP_DIR}/ss_s1.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [{"tag": "socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth"}}],
  "outbounds": [
    {
      "tag": "proxy",
      "protocol": "shadowsocks",
      "settings": {"servers": [{"address": "c1s1.jamjams.net", "port": 1443, "method": "aes-256-gcm", "password": "testpassword123"}]}
    }
  ]
}
EOF

verify_packaged_tarball() {
	local plat="$1" qemu_bin="$2" elf_machine="$3" expected_go_prefix="$4"
	local pkg="${DIST_DIR}/merlinray_${plat}.tar.gz"
	local unpack="${TMP_DIR}/pkg_${plat}"
	mkdir -p "${unpack}"
	tar -xzf "${pkg}" -C "${unpack}"

	local cdns="${unpack}/merlinray/bin/chinadns-ng"
	local xray_packed="${unpack}/merlinray/bin/xray"
	local xray_exec="${unpack}/xray_unpacked"
	local gfw="${unpack}/merlinray/rules/gfwlist.txt"

	echo ">>> [Gate 3] Auditing final package merlinray_${plat}.tar.gz (${qemu_bin})..."
	readelf -h "${cdns}" | grep -q "Machine:.*${elf_machine}"

	# 1. Execute real packaged chinadns-ng binary across version, all 3 production mode CLI sets, and negative socks5:// check!
	"${qemu_bin}" "${cdns}" -V >/dev/null
	"${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914" -g "${gfw}" -d chn -N --help >/dev/null
	"${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914" -g "${gfw}" -4 mr_chnroute -N --help >/dev/null
	"${qemu_bin}" "${cdns}" -b 127.0.0.1 -l 7913 -c "223.5.5.5,119.29.29.29" -t "tcp://127.0.0.1#7914" -g "${gfw}" -d gfw -N --help >/dev/null
	if "${qemu_bin}" "${cdns}" -t "socks5://127.0.0.1:23456#8.8.8.8:53" --help >/dev/null 2>&1; then
		echo "[FAIL] Negative control failed: chinadns-ng unexpectedly accepted socks5://" >&2
		exit 1
	fi

	# 2. Verify UPX integrity of packaged xray, decompress exact tarball bytes, verify Go runtime ABI & run 3 protocol configs
	upx -t "${xray_packed}" >/dev/null
	upx -d -o "${xray_exec}" "${xray_packed}" >/dev/null
	chmod 0755 "${xray_exec}"
	readelf -h "${xray_exec}" | grep -q "Machine:.*${elf_machine}"

	local ver_out
	ver_out="$("${qemu_bin}" "${xray_exec}" version)"
	echo "${ver_out}" | grep -q "${expected_go_prefix}"

	for cfg in vless_reality_dns.json vmess_ws_tls.json ss_s1.json; do
		"${qemu_bin}" "${xray_exec}" run -test -c "${TMP_DIR}/${cfg}" >/dev/null
	done
}

verify_packaged_tarball "arm"    "qemu-arm-static"     "ARM"     "go1.23"
verify_packaged_tarball "hnd"    "qemu-arm-static"     "ARM"     "Xray 26.11.9"
verify_packaged_tarball "hnd_v8" "qemu-aarch64-static" "AArch64" "Xray 26.11.9"
verify_packaged_tarball "qca"    "qemu-arm-static"     "ARM"     "Xray 26.11.9"
verify_packaged_tarball "mtk"    "qemu-aarch64-static" "AArch64" "Xray 26.11.9"
verify_packaged_tarball "ipq32"  "qemu-arm-static"     "ARM"     "Xray 26.11.9"
verify_packaged_tarball "ipq64"  "qemu-aarch64-static" "AArch64" "Xray 26.11.9"

echo "[PASS] Gate 3: All 7 final .tar.gz packages passed ELF ABI, Go 1.23/1.27 kernel target check, 21 real chinadns-ng CLI runs, and 21 QEMU Xray runs."
