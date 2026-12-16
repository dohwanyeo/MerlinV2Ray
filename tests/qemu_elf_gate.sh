#!/usr/bin/env bash
# Gate 3: ELF ABI verification & QEMU user-mode live Xray config validation across armv5, armv7, and arm64
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_BINS="${ROOT_DIR}/.build-work/bins"

echo ">>> [Gate 3.1] Verifying ELF headers via readelf..."
readelf -h "${WORK_BINS}/xray_armv5_raw" | grep -q "Machine:.*ARM"
readelf -h "${WORK_BINS}/xray_armv7_raw" | grep -q "Machine:.*ARM"
readelf -h "${WORK_BINS}/xray_arm64_raw" | grep -q "Machine:.*AArch64"
readelf -h "${WORK_BINS}/cdns_armv5"     | grep -q "Machine:.*ARM"
readelf -h "${WORK_BINS}/cdns_armv7"     | grep -q "Machine:.*ARM"
readelf -h "${WORK_BINS}/cdns_arm64"     | grep -q "Machine:.*AArch64"

echo ">>> [Gate 3.2] Testing VLESS/Reality, VMess, and Shadowsocks configs on armv5, armv7, and arm64 via QEMU..."
TMP_CFG_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_CFG_DIR}"' EXIT

cat > "${TMP_CFG_DIR}/vless_reality.json" <<'EOF'
{
  "log": {"loglevel": "warning"},
  "inbounds": [
    {"tag": "redir", "listen": "0.0.0.0", "port": 3333, "protocol": "dokodemo-door", "settings": {"network": "tcp,udp", "followRedirect": true}},
    {"tag": "socks", "listen": "127.0.0.1", "port": 23456, "protocol": "socks", "settings": {"auth": "noauth", "udp": true}}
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
          "publicKey": "m6_8v7yN9pL1qR3sT5uV7wX9yZ1aB3cD5eF7gH9iJ0k",
          "shortId": "1a2b3c4d",
          "spiderX": "/"
        }
      }
    },
    {"tag": "direct", "protocol": "freedom", "settings": {}}
  ]
}
EOF

cat > "${TMP_CFG_DIR}/vmess_ws_tls.json" <<'EOF'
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

cat > "${TMP_CFG_DIR}/ss_s1.json" <<'EOF'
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

for cfg in vless_reality.json vmess_ws_tls.json ss_s1.json; do
	qemu-arm-static     "${WORK_BINS}/xray_armv5_raw" run -test -c "${TMP_CFG_DIR}/${cfg}" >/dev/null
	qemu-arm-static     "${WORK_BINS}/xray_armv7_raw" run -test -c "${TMP_CFG_DIR}/${cfg}" >/dev/null
	qemu-aarch64-static "${WORK_BINS}/xray_arm64_raw" run -test -c "${TMP_CFG_DIR}/${cfg}" >/dev/null
done

echo "[PASS] Gate 3: ELF ABI & QEMU armv5/armv7/arm64 execution passed across VLESS-Reality, VMess-WS-TLS, and Shadowsocks."
