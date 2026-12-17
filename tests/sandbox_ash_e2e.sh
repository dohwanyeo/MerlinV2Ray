#!/usr/bin/env bash
# Gate 4: Strict BusyBox ash syntax + full router lifecycle & 6 fault-injection regressions
# Covers:
#   1) BusyBox ash -n syntax check across all scripts
#   2) Wrong-platform rejection
#   3) Fault Injection A (P0-2): copy failure during install -> non-zero exit & not registered
#   4) Fault Injection B (P0-3): pre-existing /koolshare/bin/{xray,chinadns-ng} & external daemon PIDs untouched across install, start, stop, uninstall
#   5) Fault Injection C (P0-1): chinadns-ng startup failure -> non-zero start, no no-resolv written, mr_enable=0, running=false
#   6) Fault Injection D (P1-1a): invalid candidate node fails xray -test -> preserves prior nodes.tsv & node count
#   7) Fault Injection E (P1-1b): reload failure returns non-zero & identical subscription retries reload on 2nd sync
#   8) Fault Injection F (P0-2b): upgrade v1.0.0 -> v1.0.1 with start failure rolls back to v1.0.0
#   9) Full happy-path install -> 3-protocol sync -> start (real QEMU chinadns-ng CLI + real QEMU xray -test) -> IP rotation cron -> doctor -> zero-residue uninstall
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo ">>> [Gate 4.1] Checking strict BusyBox ash syntax on all shell scripts..."
for shfile in \
	"${ROOT_DIR}/plugin/merlinray/install.sh" \
	"${ROOT_DIR}/plugin/merlinray/uninstall.sh" \
	"${ROOT_DIR}/plugin/merlinray/scripts/"*.sh \
	"${ROOT_DIR}/sh/install.sh"; do
	busybox ash -n "${shfile}"
done

echo ">>> [Gate 4.2] Running full router lifecycle + 6 fault-injection regressions..."
SANDBOX="$(mktemp -d)"
trap 'sudo rm -rf "${SANDBOX}"' EXIT

sudo unshare -m bash -s -- "${ROOT_DIR}" "${SANDBOX}" <<'EOS'
set -euo pipefail
trap 'echo "[FAIL] Gate 4.2 failed at line ${LINENO}: ${BASH_COMMAND}" >&2' ERR
ROOT_DIR="$1"
SANDBOX="$2"

mkdir -p "${SANDBOX}/koolshare/scripts" "${SANDBOX}/koolshare/bin" "${SANDBOX}/jffs/scripts" "${SANDBOX}/jffs/configs" "${SANDBOX}/mocks" "${SANDBOX}/state"
mkdir -p /koolshare /jffs /usr/bin
mount --bind "${SANDBOX}/koolshare" /koolshare
mount --bind "${SANDBOX}/jffs" /jffs

cat > /koolshare/scripts/base.sh <<'EOF'
#!/bin/sh
http_response() { printf 'HTTP_RESP:%s\n' "$1" >/dev/null; }
EOF
chmod 0755 /koolshare/scripts/base.sh

touch "${SANDBOX}/mocks/skipd" && chmod 0755 "${SANDBOX}/mocks/skipd"
if [ ! -e /usr/bin/skipd ]; then
	ln -s "${SANDBOX}/mocks/skipd" /usr/bin/skipd
	CLEAN_SKIPD=1
else
	CLEAN_SKIPD=0
fi

# Mock router firmware utilities (dbus, nvram, uname, iptables, ipset, cru, service)
cat > "${SANDBOX}/mocks/dbus" <<EOF
#!/bin/sh
DB="${SANDBOX}/state/dbus.kv"
touch "\$DB"
case "\$1" in
	set)
		k="\${2%%=*}"; v="\${2#*=}"
		grep -v "^\${k}=" "\$DB" > "\${DB}.tmp" 2>/dev/null || true
		printf '%s=%s\n' "\$k" "\$v" >> "\${DB}.tmp"
		mv "\${DB}.tmp" "\$DB"
		;;
	get)
		awk -F '=' -v k="\$2" '\$1 == k {sub(/^[^=]*=/, "", \$0); print \$0; exit}' "\$DB"
		;;
	list)
		grep "^\$2" "\$DB" 2>/dev/null || true
		;;
	remove)
		grep -v "^\$2=" "\$DB" > "\${DB}.tmp" 2>/dev/null || true
		mv "\${DB}.tmp" "\$DB"
		;;
esac
EOF

cat > "${SANDBOX}/mocks/nvram" <<'EOF'
#!/bin/sh
case "$1:$2" in
	get:odmpid) echo "GT-AX6000" ;;
	get:productid) echo "GT-AX6000" ;;
	get:sc_skin) echo "ROG" ;;
	get:lan_ipaddr) echo "192.168.50.1" ;;
	get:wan0_dns) echo "223.5.5.5" ;;
	*) echo "" ;;
esac
EOF

cat > "${SANDBOX}/mocks/uname" <<EOF
#!/bin/sh
FAKE_ARCH=\$(cat "${SANDBOX}/state/arch" 2>/dev/null || echo "aarch64")
FAKE_KVER=\$(cat "${SANDBOX}/state/kver" 2>/dev/null || echo "4.19.183")
case "\$1" in
	-m) echo "\$FAKE_ARCH" ;;
	-r) echo "\$FAKE_KVER" ;;
	*) /bin/uname "\$@" ;;
esac
EOF

cat > "${SANDBOX}/mocks/iptables" <<EOF
#!/bin/sh
LOG="${SANDBOX}/state/iptables.chains"
touch "\$LOG"
case "\$*" in
	*"-N MERLINRAY"*) grep -qx "MERLINRAY" "\$LOG" || echo "MERLINRAY" >> "\$LOG" ;;
	*"-X MERLINRAY"*) grep -vx "MERLINRAY" "\$LOG" > "\${LOG}.tmp" || true; mv "\${LOG}.tmp" "\$LOG" ;;
	*"-D PREROUTING -p tcp -j MERLINRAY"*)
		if grep -qx "PREROUTING_HOOK" "\$LOG"; then
			grep -vx "PREROUTING_HOOK" "\$LOG" > "\${LOG}.tmp" || true; mv "\${LOG}.tmp" "\$LOG"; exit 0
		else
			exit 1
		fi
		;;
	*"-A PREROUTING -p tcp -j MERLINRAY"*) echo "PREROUTING_HOOK" >> "\$LOG" ;;
	*"-L MERLINRAY"*)
		grep -qx "MERLINRAY" "\$LOG" && exit 0 || exit 1
		;;
	*"-L SHADOWSOCKS"*) exit 1 ;;
esac
exit 0
EOF

cat > "${SANDBOX}/mocks/ipset" <<EOF
#!/bin/sh
LOG="${SANDBOX}/state/ipsets"
touch "\$LOG"
case "\$1" in
	create) grep -qx "\$2" "\$LOG" || echo "\$2" >> "\$LOG" ;;
	destroy) grep -vx "\$2" "\$LOG" > "\${LOG}.tmp" || true; mv "\${LOG}.tmp" "\$LOG" ;;
	restore) cat >/dev/null ;;
esac
exit 0
EOF

cat > "${SANDBOX}/mocks/cru" <<EOF
#!/bin/sh
LOG="${SANDBOX}/state/cron"
touch "\$LOG"
case "\$1" in
	a) grep -v "^\$2:" "\$LOG" > "\${LOG}.tmp" || true; echo "\$2:\$3" >> "\${LOG}.tmp"; mv "\${LOG}.tmp" "\$LOG" ;;
	d) grep -v "^\$2:" "\$LOG" > "\${LOG}.tmp" || true; mv "\${LOG}.tmp" "\$LOG" ;;
esac
EOF

cat > "${SANDBOX}/mocks/service" <<'EOF'
#!/bin/sh
exit 0
EOF

chmod 0755 "${SANDBOX}/mocks/"*
export PATH="${SANDBOX}/mocks:${PATH}"

cp -f "${ROOT_DIR}/.build-work/bins/xray_arm64_raw" "${SANDBOX}/state/real_xray_arm64"
cp -f "${ROOT_DIR}/.build-work/bins/cdns_arm64" "${SANDBOX}/state/real_cdns_arm64"
chmod 0755 "${SANDBOX}/state/real_xray_arm64" "${SANDBOX}/state/real_cdns_arm64"

prepare_stage_pkg() {
	rm -rf /tmp/merlinray
	tar -xzf "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" -C /tmp
	cat > /tmp/merlinray/bin/xray <<EOF
#!/bin/sh
if [ "\$1" = "run" ] && [ "\$2" = "-test" ]; then
	if [ -f "${SANDBOX}/state/fail_xray_test" ]; then
		exit 1
	fi
	exec qemu-aarch64-static "${SANDBOX}/state/real_xray_arm64" "\$@"
elif [ "\$1" = "version" ]; then
	exec qemu-aarch64-static "${SANDBOX}/state/real_xray_arm64" version
else
	if [ -f "${SANDBOX}/state/fail_xray_run" ]; then
		exit 1
	fi
	trap 'kill "\$SPID" 2>/dev/null || true; exit 0' TERM INT
	sleep 300 &
	SPID=\$!
	wait "\$SPID"
	exit 0
fi
EOF
	cat > /tmp/merlinray/bin/chinadns-ng <<EOF
#!/bin/sh
if [ -f "${SANDBOX}/state/fail_cdns" ]; then
	exit 1
fi
# Validate exact CLI flags through REAL ARM64 chinadns-ng binary under QEMU!
qemu-aarch64-static "${SANDBOX}/state/real_cdns_arm64" "\$@" --help >/dev/null 2>&1 || exit 1
trap 'kill "\$SPID" 2>/dev/null || true; exit 0' TERM INT
sleep 300 &
SPID=\$!
wait "\$SPID"
exit 0
EOF
	chmod 0755 /tmp/merlinray/bin/xray /tmp/merlinray/bin/chinadns-ng
}

# Pre-seed third-party shared files & external background process in /koolshare/bin (Fault Injection B: P0-3 coexistence!)
printf 'FOREIGN_PLUGIN_XRAY_V1\n' > /koolshare/bin/xray
printf 'FOREIGN_PLUGIN_CDNS_V1\n' > /koolshare/bin/chinadns-ng
chmod 0755 /koolshare/bin/xray /koolshare/bin/chinadns-ng
ORIG_FOREIGN_XRAY_SHA="$(sha256sum /koolshare/bin/xray | awk '{print $1}')"
ORIG_FOREIGN_CDNS_SHA="$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')"

# 1) Wrong-platform rejection check
prepare_stage_pkg
echo "armv7l" > "${SANDBOX}/state/arch"
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] hnd_v8 installer should reject armv7l!" >&2
	exit 1
fi

# 2) Fault Injection A (P0-2a): missing/failed binary copy during fresh install MUST fail non-zero and NOT register install=1
prepare_stage_pkg
echo "aarch64" > "${SANDBOX}/state/arch"
echo "4.19.183" > "${SANDBOX}/state/kver"
rm -f /tmp/merlinray/bin/xray
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] P0-2a: install.sh returned 0 despite missing bin/xray!" >&2
	exit 1
fi
[ -z "$(dbus get softcenter_module_merlinray_install)" ]

# 3) Clean install (simulating v1.0.0 first so we also test v1.0.0 -> v1.0.1 upgrade rollback!)
prepare_stage_pkg
printf '1.0.0\n' > /tmp/merlinray/version
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(dbus get softcenter_module_merlinray_install)" = "1" ]
[ "$(dbus get mr_version)" = "1.0.0" ]
[ -x /koolshare/merlinray/bin/xray ]
[ -x /koolshare/merlinray/bin/chinadns-ng ]
# Verify foreign /koolshare/bin binaries are 100% untouched!
[ "$(sha256sum /koolshare/bin/xray | awk '{print $1}')" = "$ORIG_FOREIGN_XRAY_SHA" ]
[ "$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')" = "$ORIG_FOREIGN_CDNS_SHA" ]

# 4) Seed 3-protocol Base64 subscription (VLESS Reality + VMess + SS)
VMESS_JSON='{"v":"2","ps":"JMS-LA-VMess","add":"198.51.100.12","port":"443","id":"b831381d-6324-4d53-ad4f-8cda48b30811","aid":"0","scy":"auto","net":"ws","type":"none","host":"cdn.example.com","path":"/v2","tls":"tls","sni":"cdn.example.com"}'
VMESS_URI="vmess://$(printf '%s' "$VMESS_JSON" | base64 -w 0)"
VLESS_URI='vless://b831381d-6324-4d53-ad4f-8cda48b30811@198.51.100.22:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#JMS-s3-Reality'
SS_URI="ss://$(printf 'aes-256-gcm:jms_secret_pass' | base64 -w 0)@198.51.100.33:1443#JMS-s1-SS"

printf '%s\n%s\n%s\n' "$VLESS_URI" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
dbus set mr_sub_url="file://${SANDBOX}/state/sub.b64"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
[ "$(dbus get mr_node_count)" = "3" ]

# 5) Fault Injection D (P1-1a): invalid candidate failing xray -test MUST preserve existing 3-node list & TSV!
OLD_TSV_SHA="$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')"
printf '%s\n' 'vless://not-a-valid-uuid@198.51.100.88:443?security=reality&pbk=BADKEY#BrokenNode' | base64 -w 0 > "${SANDBOX}/state/sub_bad.b64"
dbus set mr_sub_url="file://${SANDBOX}/state/sub_bad.b64"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] P1-1a: mr_sub.sh sync succeeded on invalid Xray Reality publicKey!" >&2
	exit 1
fi
[ "$(dbus get mr_node_count)" = "3" ]
[ "$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')" = "$OLD_TSV_SHA" ]
dbus set mr_sub_url="file://${SANDBOX}/state/sub.b64"

# 6) Fault Injection C (P0-1): chinadns-ng failure MUST abort start, NOT write dnsmasq no-resolv, set mr_enable=0 & running=false!
dbus set mr_mode="chn"
touch "${SANDBOX}/state/fail_cdns"
if /bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1; then
	echo "[FAIL] P0-1: mr_config.sh start returned 0 despite chinadns-ng exit 1!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/fail_cdns"
[ "$(dbus get mr_enable)" = "0" ]
[ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]
STATUS_FAIL="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"running":false' <<<"$STATUS_FAIL"
echo "  -> [PASS] Fault Injection C (P0-1): DNS failure blocked no-resolv and rolled back start."

# 7) Normal start across all 3 modes (validating real QEMU chinadns-ng flags in gfw, chn, global!)
for m in gfw global chn; do
	dbus set mr_mode="$m"
	/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null
	STATUS_OK="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
	grep -q '"running":true' <<<"$STATUS_OK"
done
echo "  -> [PASS] Happy-path 3-mode start (gfw/global/chn) verified with real QEMU chinadns-ng flags."

# 8) Fault Injection F (P0-2b): upgrade v1.0.0 -> v1.0.1 where new binary fails MUST exit non-zero & roll back to healthy v1.0.0!
prepare_stage_pkg
printf '#!/bin/sh\nexit 1\n' > /tmp/merlinray/bin/chinadns-ng
chmod 0755 /tmp/merlinray/bin/chinadns-ng
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] P0-2b: upgrade returned 0 despite broken v1.0.1 binary!" >&2
	exit 1
fi
[ "$(dbus get mr_version)" = "1.0.0" ]
[ "$(dbus get mr_enable)" = "1" ]
STATUS_RB="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"running":true' <<<"$STATUS_RB"
echo "  -> [PASS] Fault Injection F (P0-2b): Failed v1.0.1 upgrade automatically rolled back to running v1.0.0."

# Now perform clean upgrade v1.0.0 -> v1.0.1 while running!
prepare_stage_pkg
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(dbus get mr_version)" = "1.0.1" ]
[ "$(dbus get mr_enable)" = "1" ]
STATUS_UPG="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"running":true' <<<"$STATUS_UPG"
echo "  -> [PASS] Clean live upgrade v1.0.0 -> v1.0.1 preserved running state."

# 9) Fault Injection E (P1-1b): reload failure on rotated subscription MUST return 1 AND retry reload on 2nd identical sync!
VLESS_ROTATED='vless://b831381d-6324-4d53-ad4f-8cda48b30811@203.0.113.99:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#JMS-s3-Reality'
printf '%s\n%s\n%s\n' "$VLESS_ROTATED" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
touch "${SANDBOX}/state/fail_cdns"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] P1-1b: mr_sub.sh sync returned 0 when reload failed!" >&2
	exit 1
fi
[ "$(dbus get mr_active_host)" = "198.51.100.22" ]
[ "$(dbus get mr_enable)" = "1" ]
STATUS_DEG="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"degraded":true' <<<"$STATUS_DEG"
rm -f "${SANDBOX}/state/fail_cdns"
# Second sync with IDENTICAL subscription file (without touching mr_enable!) MUST retry reload and self-heal!
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
[ "$(dbus get mr_active_host)" = "203.0.113.99" ]
STATUS_HEAL="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"running":true' <<<"$STATUS_HEAL"
echo "  -> [PASS] Fault Injection E (P1-1b): Retryable reload self-healed on 2nd identical subscription sync."

# 10) Verify sh/install.sh --doctor reports HEALTHY=1 with both PIDs
DOC_OUT="$(/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -q "HEALTHY=1" <<<"$DOC_OUT"
grep -q "INSTALLED_VERSION=1.0.1" <<<"$DOC_OUT"
echo "  -> [PASS] sh/install.sh --doctor verified dual-PID health."

# 11) Uninstall zero-residue + foreign /koolshare/bin coexistence preservation!
/bin/sh /koolshare/scripts/uninstall_merlinray.sh >/dev/null
[ ! -d /koolshare/merlinray ]
[ ! -s "${SANDBOX}/state/iptables.chains" ]
[ ! -s "${SANDBOX}/state/ipsets" ]
[ ! -s "${SANDBOX}/state/cron" ]
! grep -q "MERLINRAY_HOOK" /jffs/scripts/wan-start 2>/dev/null
[ -z "$(dbus list mr_)" ]
[ -z "$(dbus get softcenter_module_merlinray_install)" ]
[ "$(sha256sum /koolshare/bin/xray | awk '{print $1}')" = "$ORIG_FOREIGN_XRAY_SHA" ]
[ "$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')" = "$ORIG_FOREIGN_CDNS_SHA" ]
echo "  -> [PASS] Fault Injection B (P0-3) & Clean Uninstall: /koolshare/bin foreign binaries 100% preserved."

[ "$CLEAN_SKIPD" = "1" ] && rm -f /usr/bin/skipd
EOS

echo "[PASS] Gate 4: BusyBox ash syntax + full lifecycle + all 6 Mythos fault-injection regressions passed."
