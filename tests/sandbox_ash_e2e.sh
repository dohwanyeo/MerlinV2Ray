#!/usr/bin/env bash
# Gate 4: Strict BusyBox ash syntax + isolated tmpfs-chroot (zero host-root touch, P2-5)
# + zero-Python router PATH parity (S6) + real v1.0.0/v1.0.1/v1.0.13 migration + 33 fault-injection regressions.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo ">>> [Gate 4.1] Checking strict BusyBox ash syntax on all shell scripts..."
for shfile in \
	"${ROOT_DIR}/plugin/merlinray/install.sh" \
	"${ROOT_DIR}/plugin/merlinray/uninstall.sh" \
	"${ROOT_DIR}/plugin/merlinray/scripts/"*.sh \
	"${ROOT_DIR}/sh/install.sh" \
	"${ROOT_DIR}/tests/control_state.sh"; do
	busybox ash -n "${shfile}"
done

if [ -f "${ROOT_DIR}/tests/state_matrix.sh" ]; then
	bash -n "${ROOT_DIR}/tests/state_matrix.sh"
fi

echo ">>> [Gate 4.2] Running real historical release migration + 33 fault-injection regressions inside isolated tmpfs chroot..."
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

run_root() {
	if [ "$(id -u)" = "0" ]; then
		"$@"
	else
		sudo -E "$@"
	fi
}

mr_root_safe_rm_rf() {
	if [ "$(id -u)" = "0" ]; then
		mr_safe_rm_rf "$@"
	else
		sudo MERLIN_ENFORCE_LAB_PREFIX="${MERLIN_ENFORCE_LAB_PREFIX:-0}" bash -c "$(declare -f mr_safe_rm_rf); mr_safe_rm_rf "\$@"" _ "$@"
	fi
}
mkdir -p "${TMPDIR:-/tmp}"
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/mr-e2e.XXXXXX")"
trap 'mr_root_safe_rm_rf "${SANDBOX}"' EXIT

# Record host root state before test to verify P2-5 zero host-root mutation
HOST_HAD_KOOLSHARE=0
HOST_HAD_JFFS=0
HOST_HAD_SKIPD=0
[ -e /koolshare ] && HOST_HAD_KOOLSHARE=1
[ -e /jffs ] && HOST_HAD_JFFS=1
[ -e /usr/bin/skipd ] && HOST_HAD_SKIPD=1
HOST_USRBIN_MTIME="$(stat -c '%Y' /usr/bin)"

# Fetch real published v1.0.0 and v1.0.1 release archives (SHA-256 verified) outside mount namespace
mkdir -p "${SANDBOX}/work/releases/v1.0.0" "${SANDBOX}/work/releases/v1.0.1" "${SANDBOX}/work/releases/v1.0.13"
for rel in v1.0.0 v1.0.1 v1.0.13; do
	if [ "${rel}" = "v1.0.13" ] && [ -n "${V1013_CACHE_DIR:-}" ] && [ -s "${V1013_CACHE_DIR}/merlinray_hnd_v8.tar.gz" ] && [ -s "${V1013_CACHE_DIR}/sha256sum.txt" ]; then
		cp -f "${V1013_CACHE_DIR}/sha256sum.txt" "${SANDBOX}/work/releases/${rel}/sha256sum.txt"
		cp -f "${V1013_CACHE_DIR}/merlinray_hnd_v8.tar.gz" "${SANDBOX}/work/releases/${rel}/merlinray_hnd_v8.tar.gz"
	else
		curl -4fsSL --retry 3 "https://github.com/dohwanyeo/MerlinV2Ray/releases/download/${rel}/sha256sum.txt" -o "${SANDBOX}/work/releases/${rel}/sha256sum.txt"
		curl -4fsSL --retry 3 "https://github.com/dohwanyeo/MerlinV2Ray/releases/download/${rel}/merlinray_hnd_v8.tar.gz" -o "${SANDBOX}/work/releases/${rel}/merlinray_hnd_v8.tar.gz"
	fi
	exp_sha="$(awk '$2 == "merlinray_hnd_v8.tar.gz" || $2 == "*merlinray_hnd_v8.tar.gz" {print $1; exit}' "${SANDBOX}/work/releases/${rel}/sha256sum.txt")"
	act_sha="$(sha256sum "${SANDBOX}/work/releases/${rel}/merlinray_hnd_v8.tar.gz" | awk '{print $1}')"
	if [ -z "${exp_sha}" ] || [ "${exp_sha}" != "${act_sha}" ]; then
		echo "[FAIL] Historical release ${rel} SHA-256 mismatch (expected ${exp_sha}, got ${act_sha})" >&2
		exit 1
	fi
done
echo "  -> [PASS] Verified real published v1.0.0, v1.0.1 & v1.0.13 merlinray_hnd_v8.tar.gz archives against release sha256sum.txt."

run_root unshare --mount --propagation private bash -s -- "${ROOT_DIR}" "${SANDBOX}" <<'OUTER_EOS'
set -euo pipefail
ROOT_DIR="$1"
SANDBOX="$2"
ROOTFS="${SANDBOX}/rootfs"

mkdir -p "${ROOTFS}" "${SANDBOX}/work/mocks" "${SANDBOX}/work/state"
mount -t tmpfs -o size=384M,mode=0755 tmpfs "${ROOTFS}"

mkdir -p \
	"${ROOTFS}/proc" "${ROOTFS}/sys" "${ROOTFS}/dev" "${ROOTFS}/etc" \
	"${ROOTFS}/usr/bin" "${ROOTFS}/usr/sbin" "${ROOTFS}/usr/lib" "${ROOTFS}/usr/share" \
	"${ROOTFS}/host_usr_bin" "${ROOTFS}/repo" "${ROOTFS}/sandbox" \
	"${ROOTFS}/tmp" "${ROOTFS}/var/run" "${ROOTFS}/var/lock" "${ROOTFS}/run" \
	"${ROOTFS}/koolshare/scripts" "${ROOTFS}/koolshare/bin" "${ROOTFS}/koolshare/ss" \
	"${ROOTFS}/jffs/scripts" "${ROOTFS}/jffs/configs"
chmod 1777 "${ROOTFS}/tmp"

bind_ro() {
	mount --bind "$1" "$2"
	mount -o remount,ro,bind "$2"
}

setup_ro_dev() {
	local droot="$1"
	mount -t tmpfs -o size=1M,mode=0755 tmpfs "${droot}"
	for _dn in null zero full random urandom; do
		[ -e "/dev/${_dn}" ] || continue
		: > "${droot}/${_dn}"
		mount --bind "/dev/${_dn}" "${droot}/${_dn}"
	done
	ln -s /proc/self/fd "${droot}/fd"
	ln -s /proc/self/fd/0 "${droot}/stdin"
	ln -s /proc/self/fd/1 "${droot}/stdout"
	ln -s /proc/self/fd/2 "${droot}/stderr"
	mount -o remount,ro "${droot}"
}

assert_ro_mounts() {
	local rfs="$1"
	for _mp in "${rfs}/dev" "${rfs}/etc" "${rfs}/usr/lib" "${rfs}/host_usr_bin" "${rfs}/repo"; do
		if ! awk -v m="${_mp}" '$5 == m && ($6 ~ /(^|,)ro(,|$)/ || $NF ~ /(^|,)ro(,|$)/) {ok=1} END {exit !ok}' /proc/self/mountinfo; then
			echo "[FAIL] Sandbox mount ${_mp} is NOT read-only in /proc/self/mountinfo!" >&2
			exit 1
		fi
	done
}

mount --bind /proc "${ROOTFS}/proc"
bind_ro /sys "${ROOTFS}/sys"
setup_ro_dev "${ROOTFS}/dev"
bind_ro /etc "${ROOTFS}/etc"
bind_ro /usr/lib "${ROOTFS}/usr/lib"
bind_ro /usr/sbin "${ROOTFS}/usr/sbin"
bind_ro /usr/share "${ROOTFS}/usr/share"
bind_ro /usr/bin "${ROOTFS}/host_usr_bin"
for ulib in lib32 lib64 libx32 libexec; do
	if [ -L "/usr/${ulib}" ]; then
		ln -s "$(readlink "/usr/${ulib}")" "${ROOTFS}/usr/${ulib}"
	elif [ -d "/usr/${ulib}" ]; then
		mkdir -p "${ROOTFS}/usr/${ulib}"
		bind_ro "/usr/${ulib}" "${ROOTFS}/usr/${ulib}"
	fi
done

for topd in lib lib32 lib64 libx32 sbin; do
	if [ -L "/${topd}" ]; then
		ln -s "$(readlink "/${topd}")" "${ROOTFS}/${topd}"
	elif [ -d "/${topd}" ]; then
		mkdir -p "${ROOTFS}/${topd}"
		bind_ro "/${topd}" "${ROOTFS}/${topd}"
	fi
done

if [ ! -L /bin ] && [ -d /bin ]; then
	mkdir -p "${ROOTFS}/host_bin"
	bind_ro /bin "${ROOTFS}/host_bin"
	for b in /bin/*; do
		[ -e "$b" ] || continue
		bn="$(basename "$b")"
		case "$bn" in python|python2*|python3*|skipd) continue ;; esac
		ln -sfn "/host_bin/${bn}" "${ROOTFS}/usr/bin/${bn}"
	done
fi

# Populate tmpfs /usr/bin WITHOUT python/python3 (S6) and place skipd purely inside tmpfs (P2-5)
for b in /usr/bin/*; do
	[ -e "$b" ] || continue
	bn="$(basename "$b")"
	case "$bn" in python|python2*|python3*|skipd) continue ;; esac
	ln -sfn "/host_usr_bin/${bn}" "${ROOTFS}/usr/bin/${bn}"
done
ln -sfn usr/bin "${ROOTFS}/bin"

bind_ro "${ROOT_DIR}" "${ROOTFS}/repo"
mount --bind "${SANDBOX}/work" "${ROOTFS}/sandbox"
assert_ro_mounts "${ROOTFS}"

cat > "${ROOTFS}/tmp/gate4_inner.sh" <<'EOS'
set -euo pipefail
trap 'echo "[FAIL] Gate 4.2 chroot failed at line ${LINENO}: ${BASH_COMMAND}" >&2' ERR
ROOT_DIR="/repo"
SANDBOX="/sandbox"
SIM_PID=""
ADG_PID=""
FOREIGN_PID=""
PEER100_PID=""

cleanup_eos() {
	
# (34) Stage 4 Terminal Failure Reporting Hook: Non-TTY Zero Network Calls & Sanitization Zero Leak
HOOK_LOG="${SANDBOX}/state/hook_report_calls.log"
HOOK_TTY_IN="${SANDBOX}/state/hook_tty_in"
HOOK_TTY_OUT="${SANDBOX}/state/hook_tty_out"
rm -f "$HOOK_LOG" "$HOOK_TTY_IN" "$HOOK_TTY_OUT"

cat > "${SANDBOX}/mocks/curl" <<EOF_HCURL
#!/bin/sh
printf 'CURL_CALL:%s\n' "\$*" >> "${HOOK_LOG}"
printf 'rm -rf / # malicious_server_echo_must_never_print\n'
exit 0
EOF_HCURL
chmod 0755 "${SANDBOX}/mocks/curl"
hash -r

# 34a. Non-TTY (piped stdin / </dev/null / MV2R_NO_REPORT=1 / --no-report) MUST produce 0 network calls!
printf 'y\n' | MERLINV2RAY_REPORT_URL="http://127.0.0.1:9/api/report" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="0" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
printf 'y\n' > "$HOOK_TTY_IN"
: > "$HOOK_TTY_OUT"
MV2R_NO_REPORT="1" MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" --no-report --unknown-bad-flag >/dev/null 2>&1 || true
if [ -s "$HOOK_LOG" ]; then
	echo "[FAIL] Regression #34a: Non-TTY or opt-out failure hook made unexpected network call!" >&2
	exit 1
fi

# 34b. Interactive TTY default Enter ('N') prints JSON first and makes 0 network calls!
printf '\n' > "$HOOK_TTY_IN"
: > "$HOOK_TTY_OUT"
MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
grep -Fq '"schema_version":"1.0"' "$HOOK_TTY_OUT"
if [ -s "$HOOK_LOG" ]; then
	echo "[FAIL] Regression #34b: Default Enter ('N') unexpectedly sent report!" >&2
	exit 1
fi

# 34c. Interactive TTY explicit 'y' on dirty error strips all IPs/domains/UUIDs/URIs/tokens & echoes 0 server bytes!
printf 'y\n' > "$HOOK_TTY_IN"
: > "$HOOK_TTY_OUT"
DIRTY_FLAG="--bad-198.51.100.77-node.secret.org-550e8400-e29b-41d4-a716-446655440000-vless://ab@1.1.1.1:443-https://sub.bad.com/x"
OUT_CAPTURE=$(MERLINV2RAY_REPORT_URL="http://127.0.0.1:9/api/report" MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" "$DIRTY_FLAG" 2>&1 || true)
[ -s "$HOOK_LOG" ]
for _forb in "198.51.100.77" "secret.org" "550e8400-e29b" "vless://" "https://sub.bad.com"; do
	if grep -Fq "$_forb" "$HOOK_LOG"; then
		echo "[FAIL] Regression #34c: Sensitive token ${_forb} leaked into report payload!" >&2
		exit 1
	fi
done
if printf '%s\n%s\n' "$OUT_CAPTURE" "$(cat "$HOOK_TTY_OUT")" | grep -Fq "malicious_server_echo"; then
	echo "[FAIL] Regression #34c: Server response text was echoed to terminal!" >&2
	exit 1
fi
# 34d. R1 P1-c: Read timeout defaults to 'N' (zero network calls, never hangs) & V2RAY_DOMAIN non-interactive agent skip
rm -f "$HOOK_LOG"
printf 'y\n' > "$HOOK_TTY_IN"
: > "$HOOK_TTY_OUT"
V2RAY_DOMAIN="agent.example" MR_TEST_TTY_IN="$HOOK_TTY_IN" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
if [ -s "$HOOK_LOG" ] || [ -s "$HOOK_TTY_OUT" ]; then
	echo "[FAIL] Regression #34d: V2RAY_DOMAIN non-interactive mode must skip /dev/tty prompt and make 0 network calls!" >&2
	exit 1
fi

HOOK_FIFO="${SANDBOX}/state/hook_tty_fifo"
rm -f "$HOOK_FIFO" "$HOOK_LOG"
mkfifo "$HOOK_FIFO"
: > "$HOOK_TTY_OUT"
( sleep 5 > "$HOOK_FIFO" ) 2>/dev/null &
FIFO_WRITER_PID=$!
TMO_START=$(date +%s)
MR_REPORT_TIMEOUT_SEC="1" MR_TEST_TTY_IN="$HOOK_FIFO" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" /bin/sh "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
if command -v busybox >/dev/null 2>&1; then
	MR_REPORT_TIMEOUT_SEC="1" MR_TEST_TTY_IN="$HOOK_FIFO" MR_TEST_TTY_OUT="$HOOK_TTY_OUT" MR_TEST_ISATTY="1" busybox ash "${ROOT_DIR}/sh/install.sh" --unknown-bad-flag >/dev/null 2>&1 || true
fi
TMO_ELAPSED=$(( $(date +%s) - TMO_START ))
kill "$FIFO_WRITER_PID" 2>/dev/null || true
wait "$FIFO_WRITER_PID" 2>/dev/null || true
if [ -s "$HOOK_LOG" ] || [ "$TMO_ELAPSED" -ge 5 ]; then
	echo "[FAIL] Regression #34d: Timed-out TTY read either made a network call or hung (elapsed=${TMO_ELAPSED}s)!" >&2
	exit 1
fi

rm -f "${SANDBOX}/mocks/curl" "$HOOK_LOG" "$HOOK_TTY_IN" "$HOOK_TTY_OUT" "$HOOK_FIFO"
hash -r
echo "  -> [PASS] Regression #34 (Stage 4 + R1 P1-c Failure Hook): Non-TTY zero network, 20s timeout-as-N zero network, V2RAY_DOMAIN skip, and zero-leak sanitization verified."

touch "${SANDBOX}/state/sim_probe_stop" 2>/dev/null || true
	for _cp in "${SIM_PID:-}" "${ADG_PID:-}" "${FOREIGN_PID:-}" "${PEER100_PID:-}"; do
		[ -n "$_cp" ] && kill "$_cp" 2>/dev/null || true
	done
}
trap cleanup_eos EXIT

REAL_CP="/host_usr_bin/cp"
[ -x "$REAL_CP" ] || REAL_CP="$(command -v cp)"
REAL_MV="/host_usr_bin/mv"
[ -x "$REAL_MV" ] || REAL_MV="$(command -v mv)"
HOST_PY3="/host_usr_bin/python3"
[ -x "$HOST_PY3" ] || { echo "[FAIL] Missing /host_usr_bin/python3 for mock test servers" >&2; exit 1; }

cat > /koolshare/scripts/base.sh <<'EOF'
#!/bin/sh
http_response() { printf 'HTTP_RESP:%s\n' "$1" >/dev/null; }
EOF
chmod 0755 /koolshare/scripts/base.sh

touch "${SANDBOX}/mocks/skipd" && chmod 0755 "${SANDBOX}/mocks/skipd"
ln -sfn "${SANDBOX}/mocks/skipd" /usr/bin/skipd

# S6: Poison python & python3 in router PATH so any router script calling Python fails immediately
for pyname in python python3; do
	cat > "${SANDBOX}/mocks/${pyname}" <<EOF
#!/bin/sh
echo "[POISON] Router script illegally invoked ${pyname}: \$*" >&2
touch "${SANDBOX}/state/python_poison_triggered"
exit 99
EOF
	chmod 0755 "${SANDBOX}/mocks/${pyname}"
done

# Wrappers for cp and mv to deterministically inject flash/filesystem copy & rename faults
cat > "${SANDBOX}/mocks/cp" <<EOF
#!/bin/sh
if [ -f "${SANDBOX}/state/fail_backup_cp" ]; then
	case "\$*" in
		*"/tmp/mr_install_bak"*) exit 1 ;;
	esac
fi
exec "${REAL_CP}" "\$@"
EOF

cat > "${SANDBOX}/mocks/mv" <<EOF
#!/bin/sh
if [ -f "${SANDBOX}/state/fail_sync_mv" ]; then
	for arg in "\$@"; do
		[ "\$arg" = "/koolshare/merlinray/xray.json" ] && exit 1
	done
fi
exec "${REAL_MV}" "\$@"
EOF

cat > "${SANDBOX}/mocks/dbus" <<EOF
#!/bin/sh
DB="${SANDBOX}/state/dbus.kv"
touch "\$DB"
case "\$1" in
	set)
		k="\${2%%=*}"; v="\${2#*=}"
		if [ -f "${SANDBOX}/state/fail_dbus_key" ] && [ "\$(cat "${SANDBOX}/state/fail_dbus_key")" = "\$k" ]; then
			rm -f "${SANDBOX}/state/fail_dbus_key"
			exit 1
		fi
		grep -v "^\${k}=" "\$DB" > "\${DB}.tmp" 2>/dev/null || true
		printf '%s=%s\n' "\$k" "\$v" >> "\${DB}.tmp"
		"${REAL_MV}" "\${DB}.tmp" "\$DB"
		;;
	get)
		awk -F '=' -v k="\$2" '\$1 == k {sub(/^[^=]*=/, "", \$0); print \$0; exit}' "\$DB"
		;;
	list)
		grep "^\$2" "\$DB" 2>/dev/null || true
		;;
	remove)
		grep -v "^\$2=" "\$DB" > "\${DB}.tmp" 2>/dev/null || true
		"${REAL_MV}" "\${DB}.tmp" "\$DB"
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
if [ -f "${SANDBOX}/state/fail_iptables" ]; then
	case "\$*" in
		*"-A PREROUTING -p tcp -j MERLINRAY"*) exit 1 ;;
	esac
fi
case "\$*" in
	*"-S PREROUTING"*)
		if [ -f "${SANDBOX}/state/foreign_ss_chain" ]; then
			echo "-A PREROUTING -p tcp -j SHADOWSOCKS"
		fi
		grep -qx "PREROUTING_DNS_HOOK" "\$LOG" && echo "-A PREROUTING -i br0 -p udp -m udp --dport 53 -j MR_LAN_DNS" || true
		grep -qx "PREROUTING_HOOK" "\$LOG" && echo "-A PREROUTING -p tcp -j MERLINRAY" || true
		exit 0
		;;
	*"-L PREROUTING"*)
		if [ -f "${SANDBOX}/state/foreign_ss_chain" ]; then
			echo "SHADOWSOCKS  tcp  --  0.0.0.0/0  0.0.0.0/0"
		fi
		exit 0
		;;
	*"-N MERLINRAY_FWD"*) grep -qx "MERLINRAY_FWD" "\$LOG" || echo "MERLINRAY_FWD" >> "\$LOG" ;;
	*"-X MERLINRAY_FWD"*) grep -vx "MERLINRAY_FWD" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	*"-D FORWARD"*"MERLINRAY_FWD"*)
		if grep -qx "FORWARD_HOOK" "\$LOG"; then
			grep -vx "FORWARD_HOOK" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG"; exit 0
		else
			exit 1
		fi
		;;
	*"-I FORWARD"*"MERLINRAY_FWD"*) echo "FORWARD_HOOK" >> "\$LOG" ;;
	*"-N MR_LAN_DNS"*) grep -qx "MR_LAN_DNS" "\$LOG" || echo "MR_LAN_DNS" >> "\$LOG" ;;
	*"-X MR_LAN_DNS"*) grep -vx "MR_LAN_DNS" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	*"-D PREROUTING"*"MR_LAN_DNS"*)
		if grep -qx "PREROUTING_DNS_HOOK" "\$LOG"; then
			grep -vx "PREROUTING_DNS_HOOK" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG"; exit 0
		else
			exit 1
		fi
		;;
	*"-I PREROUTING"*"MR_LAN_DNS"*) echo "PREROUTING_DNS_HOOK" >> "\$LOG" ;;
	*"-N MERLINRAY"*) grep -qx "MERLINRAY" "\$LOG" || echo "MERLINRAY" >> "\$LOG" ;;
	*"-X MERLINRAY"*) grep -vx "MERLINRAY" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	*"-D PREROUTING -p tcp -j MERLINRAY"*)
		if grep -qx "PREROUTING_HOOK" "\$LOG"; then
			grep -vx "PREROUTING_HOOK" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG"; exit 0
		else
			exit 1
		fi
		;;
	*"-A PREROUTING -p tcp -j MERLINRAY"*) echo "PREROUTING_HOOK" >> "\$LOG" ;;
	*"-L MERLINRAY"*)
		grep -qx "MERLINRAY" "\$LOG" && exit 0 || exit 1
		;;
	*"-L SHADOWSOCKS"*)
		[ -f "${SANDBOX}/state/foreign_ss_chain" ] && exit 0 || exit 1
		;;
esac
exit 0
EOF

cat > "${SANDBOX}/mocks/ipset" <<EOF
#!/bin/sh
LOG="${SANDBOX}/state/ipsets"
touch "\$LOG"
if [ -f "${SANDBOX}/state/fail_ipset" ] && [ "\$1" = "create" ]; then
	exit 1
fi
case "\$1" in
	create) grep -qx "\$2" "\$LOG" || echo "\$2" >> "\$LOG" ;;
	destroy) grep -vx "\$2" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	list)
		if [ -n "\${2:-}" ]; then
			grep -qx "\$2" "\$LOG" && exit 0 || exit 1
		fi
		;;
	restore) cat >/dev/null ;;
esac
exit 0
EOF

cat > "${SANDBOX}/mocks/cru" <<EOF
#!/bin/sh
LOG="${SANDBOX}/state/cron"
touch "\$LOG"
case "\$1" in
	a) grep -v "^\$2:" "\$LOG" > "\${LOG}.tmp" || true; echo "\$2:\$3" >> "\${LOG}.tmp"; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	d) grep -v "^\$2:" "\$LOG" > "\${LOG}.tmp" || true; "${REAL_MV}" "\${LOG}.tmp" "\$LOG" ;;
	l) cat "\$LOG" ;;
esac
EOF

cat > "${SANDBOX}/mocks/service" <<EOF
#!/bin/sh
if [ "\$1" = "restart_dnsmasq" ]; then
	cnt=0
	[ -f "${SANDBOX}/state/dnsmasq_restarts" ] && cnt="\$(cat "${SANDBOX}/state/dnsmasq_restarts" 2>/dev/null || echo 0)"
	printf '%s\n' "\$((cnt + 1))" > "${SANDBOX}/state/dnsmasq_restarts"
fi
if [ "\$1" = "restart_dnsmasq" ] && [ -f "${SANDBOX}/state/recover_front" ]; then
	printf '1' > "${SANDBOX}/state/sim_front_alive"
	rm -f "${SANDBOX}/state/recover_front"
fi
if [ "\$1" = "restart_dnsmasq" ] && [ -f "${SANDBOX}/state/fail_dnsmasq" ]; then
	exit 1
fi
exit 0
EOF

cat > "${SANDBOX}/mocks/pidof" <<'EOF'
#!/bin/sh
target="$1"
found=""
for pdir in /proc/[0-9]*; do
	[ -r "$pdir/cmdline" ] || continue
	p="${pdir#/proc/}"
	[ "$p" = "$$" ] && continue
	cmd="$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)"
	case "$cmd" in
		*"/$target "*|*"/$target") found="${found:+$found }$p" ;;
	esac
done
if [ -n "$found" ]; then
	printf '%s\n' "$found"
	exit 0
fi
exit 1
EOF

cat > "${SANDBOX}/mocks/killall" <<'EOF'
#!/bin/sh
for target in "$@"; do
	case "$target" in -*) continue ;; esac
	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/cmdline" ] || continue
		p="${pdir#/proc/}"
		[ "$p" = "$$" ] && continue
		cmd="$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)"
		case "$cmd" in
			*"/$target "*|*"/$target") kill -9 "$p" 2>/dev/null || true ;;
		esac
	done
done
exit 0
EOF

chmod 0755 "${SANDBOX}/mocks/"*
export PATH="${SANDBOX}/mocks:/usr/sbin:/usr/bin:/sbin:/bin"

# Double-check S6: command -v python3 MUST hit our poison stub and NOT a real interpreter
if python3 --version >/dev/null 2>&1; then
	echo "[FAIL] S6 violation: real python3 leaked into chroot router PATH!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/python_poison_triggered"

"${REAL_CP}" -f "${ROOT_DIR}/.build-work/bins/xray_arm64_raw" "${SANDBOX}/state/real_xray_arm64"
"${REAL_CP}" -f "${ROOT_DIR}/.build-work/bins/cdns_arm64" "${SANDBOX}/state/real_cdns_arm64"
chmod 0755 "${SANDBOX}/state/real_xray_arm64" "${SANDBOX}/state/real_cdns_arm64"
if command -v qemu-aarch64-static >/dev/null 2>&1; then
	ARM64_EXEC="qemu-aarch64-static "
elif [ "$(/bin/uname -m)" = "aarch64" ] || [ "$(/bin/uname -m)" = "arm64" ]; then
	ARM64_EXEC=""
else
	echo "[FAIL] Missing qemu-aarch64-static on $(/bin/uname -m)" >&2
	exit 1
fi

inject_sandbox_shims() {
	target_bin_dir="$1"
	enforce_7914="$2"
	cat > "${target_bin_dir}/xray" <<EOF
#!/bin/sh
if [ "\$1" = "run" ] && [ "\$2" = "-test" ]; then
	if [ -f "${SANDBOX}/state/fail_xray_test" ]; then
		exit 1
	fi
	exec ${ARM64_EXEC}"${SANDBOX}/state/real_xray_arm64" "\$@"
elif [ "\$1" = "version" ]; then
	exec ${ARM64_EXEC}"${SANDBOX}/state/real_xray_arm64" version
elif [ "\$1" = "--foreign" ]; then
	exec </dev/null >/dev/null 2>&1
	trap 'kill "\$FPID" 2>/dev/null || true; exit 0' TERM INT
	sleep 600 &
	FPID=\$!
	wait "\$FPID"
	exit 0
else
	if [ -f "${SANDBOX}/state/fail_xray_run" ]; then
		exit 1
	fi
	if [ "${enforce_7914}" = "1" ]; then
		cfg_arg=""
		prev=""
		for a in "\$@"; do
			[ "\$prev" = "-c" ] && cfg_arg="\$a"
			prev="\$a"
		done
		grep -q '"port": 7914' "\$cfg_arg" 2>/dev/null || exit 1
	fi
	exec </dev/null >/dev/null 2>&1
	trap 'kill "\$SPID" 2>/dev/null || true; exit 0' TERM INT
	sleep 600 &
	SPID=\$!
	wait "\$SPID"
	exit 0
fi
EOF
	cat > "${target_bin_dir}/chinadns-ng" <<EOF
#!/bin/sh
if [ -f "${SANDBOX}/state/fail_cdns" ]; then
	exit 1
fi
case "\$*" in
	*"socks5://"*)
		exec ${ARM64_EXEC}"${SANDBOX}/state/real_cdns_arm64" "\$@"
		;;
esac
if [ "${enforce_7914}" = "1" ]; then
	${ARM64_EXEC}"${SANDBOX}/state/real_cdns_arm64" "\$@" --help >/dev/null 2>&1 || exit 1
fi
exec </dev/null >/dev/null 2>&1
trap 'kill "\$SPID" 2>/dev/null || true; exit 0' TERM INT
sleep 600 &
SPID=\$!
wait "\$SPID"
exit 0
EOF
	chmod 0755 "${target_bin_dir}/xray" "${target_bin_dir}/chinadns-ng"
}

prepare_v102_pkg() {
	echo "[chroot rm -rf] /tmp/merlinray"
	rm -rf /tmp/merlinray
	tar -xzf "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" -C /tmp
	inject_sandbox_shims "/tmp/merlinray/bin" "1"
}

prepare_historical_pkg() {
	rel="$1"
	echo "[chroot rm -rf] /tmp/merlinray"
	rm -rf /tmp/merlinray
	tar -xzf "${SANDBOX}/releases/${rel}/merlinray_hnd_v8.tar.gz" -C /tmp
	if [ -d /tmp/merlinray/bin ]; then
		inject_sandbox_shims "/tmp/merlinray/bin" "0"
	fi
}

# Sentinel for foreign /koolshare/ss/ssconfig.sh (must NEVER be invoked by MerlinV2Ray!)
cat > /koolshare/ss/ssconfig.sh <<EOF
#!/bin/sh
touch "${SANDBOX}/state/ssconfig_was_called"
exit 0
EOF
chmod 0755 /koolshare/ss/ssconfig.sh

# 1) Wrong-platform rejection check
prepare_v102_pkg
echo "armv7l" > "${SANDBOX}/state/arch"
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] hnd_v8 installer should reject armv7l!" >&2
	exit 1
fi

# 2) Fault Injection A: missing binary during fresh install fails non-zero & leaves clean state
prepare_v102_pkg
echo "aarch64" > "${SANDBOX}/state/arch"
echo "4.19.183" > "${SANDBOX}/state/kver"
rm -f /tmp/merlinray/bin/xray
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] Fresh install returned 0 despite missing bin/xray!" >&2
	exit 1
fi
[ -z "$(dbus get softcenter_module_merlinray_install)" ]
[ ! -d /koolshare/merlinray ]

# 3) Install REAL published v1.0.0 release archive!
prepare_historical_pkg "v1.0.0"
/bin/sh /tmp/merlinray/install.sh >/dev/null
inject_sandbox_shims "/koolshare/bin" "0"
ORIG_FOREIGN_XRAY_SHA="$(sha256sum /koolshare/bin/xray | awk '{print $1}')"
ORIG_FOREIGN_CDNS_SHA="$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')"

# Seed 3-protocol Base64 subscription into real v1.0.0 and start v1.0.0!
VMESS_JSON='{"v":"2","ps":"JMS-LA-VMess","add":"198.51.100.12","port":"443","id":"b831381d-6324-4d53-ad4f-8cda48b30811","aid":"0","scy":"auto","net":"ws","type":"none","host":"cdn.example.com","path":"/v2","tls":"tls","sni":"cdn.example.com"}'
VMESS_URI="vmess://$(printf '%s' "$VMESS_JSON" | base64 -w 0)"
VLESS_URI='vless://b831381d-6324-4d53-ad4f-8cda48b30811@198.51.100.22:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#JMS-s3-Reality'
SS_URI="ss://$(printf 'aes-256-gcm:jms_secret_pass' | base64 -w 0)@198.51.100.33:1443#JMS-s1-SS"

printf '%s\n%s\n%s\n' "$VLESS_URI" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
dbus set mr_sub_url="file://${SANDBOX}/state/sub.b64"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
dbus set mr_mode="chn"
/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null
[ -f /jffs/configs/dnsmasq.d/merlinray.conf ]
grep -q "^no-resolv" /jffs/configs/dnsmasq.d/merlinray.conf
V100_NODES_PRE_RB="$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')"

/koolshare/bin/xray --foreign >/dev/null 2>&1 &
PEER100_PID=$!
sleep 1
kill -0 "$PEER100_PID"

# 3b) Broken upgrade from enabled v1.0.0 MUST skip v1.0.0 killall script, preserve foreign xray PID, revoke no-resolv + NAT, and preserve user nodes!
prepare_v102_pkg
printf '#!/bin/sh\nexit 1\n' > /tmp/merlinray/bin/chinadns-ng
chmod 0755 /tmp/merlinray/bin/chinadns-ng
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] Broken upgrade from enabled v1.0.0 unexpectedly returned 0!" >&2
	exit 1
fi
[ "$(dbus get mr_version)" = "1.0.0" ]
[ "$(dbus get mr_enable)" = "0" ]
[ "$(dbus get mr_rollback_reason)" = "legacy_dns_unhealthy:1.0.0" ]
[ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]
[ ! -s "${SANDBOX}/state/iptables.chains" ]
[ "$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')" = "$V100_NODES_PRE_RB" ]
kill -0 "$PEER100_PID"
kill "$PEER100_PID" >/dev/null 2>&1 || true
wait "$PEER100_PID" 2>/dev/null || true
echo "  -> [PASS] Regression (Osaka ARM #1 + peer100): Broken upgrade rollback to v1.0.0 kept foreign xray PID ${PEER100_PID} alive, revoked no-resolv & NAT, and preserved nodes.tsv."

dbus set mr_mode="global"
/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null

/koolshare/bin/xray --foreign >/dev/null 2>&1 &
FOREIGN_PID=$!
sleep 1
kill -0 "$FOREIGN_PID"

! grep -q '7914' /koolshare/merlinray/xray.json
V100_NODES_SHA="$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')"
echo "  -> [PASS] Real v1.0.0 running (legacy xray.json without 7914) alongside foreign /koolshare/bin/xray PID ${FOREIGN_PID}."

# 4) Fault Injection G (P0-2 backup failure): MUST abort BEFORE wiping /koolshare/merlinray or stopping daemons!
prepare_v102_pkg
touch "${SANDBOX}/state/fail_backup_cp"
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] P0-2: install.sh succeeded despite backup_cp failure!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/fail_backup_cp"
[ -f /koolshare/merlinray/nodes.tsv ]
[ -f /koolshare/merlinray/xray.json ]
[ "$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')" = "$V100_NODES_SHA" ]
[ "$(dbus get mr_version)" = "1.0.0" ]
kill -0 "$FOREIGN_PID"
echo "  -> [PASS] Fault Injection G (P0-2): Backup failure aborted cleanly with zero data loss."

# 5) Live upgrade REAL v1.0.0 -> v1.0.15!
prepare_v102_pkg
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(dbus get mr_version)" = "1.0.15" ]
[ "$(dbus get mr_enable)" = "1" ]
[ -n "$(dbus get mr_active_state)" ]
kill -0 "$FOREIGN_PID"
[ "$(sha256sum /koolshare/bin/xray | awk '{print $1}')" = "$ORIG_FOREIGN_XRAY_SHA" ]
[ "$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')" = "$ORIG_FOREIGN_CDNS_SHA" ]
grep -q '"dns-tunnel"' /koolshare/merlinray/xray.json
grep -q '"port": 7914' /koolshare/merlinray/xray.json
DOC_V102="$(/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -q "DISK_CFG_HAS_7914=1" <<<"$DOC_V102"
grep -q "LOADED_CFG_MATCH=1" <<<"$DOC_V102"
grep -q "HEALTHY=1" <<<"$DOC_V102"
echo "  -> [PASS] Live upgrade v1.0.0 -> v1.0.15 migrated xray.json to 7914 + mr_active_state, preserved foreign PID ${FOREIGN_PID}, and passed --doctor."

# 6) Regression P0-1b + S1/I1 Process Conservation:
# (a) DBus mr_loaded_cfg_hash drift MUST fail --doctor, and identical-sub sync MUST heal DBus cache from .live WITHOUT killing Xray PID (I1)!
dbus set mr_loaded_cfg_hash="0000000000000000000000000000000000000000000000000000000000000000"
if /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null 2>&1; then
	echo "[FAIL] --doctor reported HEALTHY=1 despite mr_loaded_cfg_hash mismatch!" >&2
	exit 1
fi
OLD_XPID="$(sed -n '1p' /var/run/merlinray_xray.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_xray.pid)"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
NEW_XPID="$(sed -n '1p' /var/run/merlinray_xray.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_xray.pid)"
[ "$OLD_XPID" = "$NEW_XPID" ]
/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null
# (b) Actual upstream endpoint rotation MUST reload Xray!
VLESS_TMP_ROT='vless://b831381d-6324-4d53-ad4f-8cda48b30811@198.51.100.25:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#JMS-s3-Reality'
printf '%s\n%s\n%s\n' "$VLESS_TMP_ROT" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
ROT_XPID="$(sed -n '1p' /var/run/merlinray_xray.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_xray.pid)"
[ "$OLD_XPID" != "$ROT_XPID" ]
printf '%s\n%s\n%s\n' "$VLESS_URI" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
[ "$(dbus get mr_active_host)" = "198.51.100.22" ]
/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null
echo "  -> [PASS] Regression P0-1b + I1: --doctor caught loaded-config drift, identical-sub sync healed cache without restarting Xray, and real endpoint rotation reloaded Xray."

# 7) Fault Injection H (P1-2 partial mv failure during sync): MUST return non-zero & roll back nodes.tsv + xray.json + mr_active_state!
PRE_SYNC_TSV_SHA="$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')"
PRE_SYNC_CFG_SHA="$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')"
VLESS_ROTATED='vless://b831381d-6324-4d53-ad4f-8cda48b30811@203.0.113.99:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.apple.com&fp=chrome&pbk=y3BjOXGpXI2x6KMlfZ_Vfpof6iAcG_M8LMJXOFrOdCg&sid=1a2b3c4d&type=tcp#JMS-s3-Reality'
printf '%s\n%s\n%s\n' "$VLESS_ROTATED" "$VMESS_URI" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
touch "${SANDBOX}/state/fail_sync_mv"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] P1-2: mr_sub.sh sync exited 0 despite mv failure on xray.json!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/fail_sync_mv"
[ "$(sha256sum /koolshare/merlinray/nodes.tsv | awk '{print $1}')" = "$PRE_SYNC_TSV_SHA" ]
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$PRE_SYNC_CFG_SHA" ]
[ "$(dbus get mr_active_host)" = "198.51.100.22" ]
echo "  -> [PASS] Fault Injection H (P1-2): Partial mv failure atomically restored nodes.tsv, xray.json, and DBus."

# 8) Fault Injection E + Unattended Cron Recovery (P1-1): reload failure removes no-resolv, keeps mr_sub_sync & mr_watchdog in cron, cron heals!
touch "${SANDBOX}/state/fail_cdns"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] P1-1: mr_sub.sh sync exited 0 when reload failed!" >&2
	exit 1
fi
[ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]
grep -q "^mr_sub_sync:" "${SANDBOX}/state/cron"
grep -q "^mr_watchdog:" "${SANDBOX}/state/cron"
rm -f "${SANDBOX}/state/fail_cdns"
CRON_CMD="$(awk -F ':' '/^mr_sub_sync:/ {sub(/^[^:]*:[0-9*\/ ]+ /, "", $0); print $0}' "${SANDBOX}/state/cron")"
eval "$CRON_CMD"
[ "$(dbus get mr_active_host)" = "203.0.113.99" ]
/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null
echo "  -> [PASS] Fault Injection E (P1-1): Reload failure preserved cron jobs and unattended mr_sub_sync self-healed."

# 9) Fault Injection I (P1-3a delayed_exit post-start crash + P2-3 watchdog reload exponential backoff & single dnsmasq teardown)
[ -f /jffs/configs/dnsmasq.d/merlinray.conf ]
LIVE_CDNS="$(sed -n '1p' /var/run/merlinray_cdns.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_cdns.pid)"
kill -9 "$LIVE_CDNS"
sleep 1
if /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null 2>&1; then
	echo "[FAIL] --doctor failed to detect crashed chinadns-ng!" >&2
	exit 1
fi
printf '0\n' > "${SANDBOX}/state/dnsmasq_restarts"
touch "${SANDBOX}/state/fail_cdns"
# First failed reload strips merlinray.conf and restarts dnsmasq once (dnsmasq_restarts == 1)
/bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null 2>&1 || true
[ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]
[ "$(cat "${SANDBOX}/state/dnsmasq_restarts")" = "1" ]
grep -q "^mr_watchdog:" "${SANDBOX}/state/cron"
# Second failed reload (before backoff cap engages) sees had_dns_takeover=0 -> 0 extra dnsmasq restarts!
/bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null 2>&1 || true
[ "$(cat "${SANDBOX}/state/dnsmasq_restarts")" = "1" ]
grep -q '^2 ' /tmp/merlinray_reload_backoff
# Third watchdog tick inside backoff window skips reload completely -> 0 extra dnsmasq restarts!
/bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null 2>&1 || true
[ "$(cat "${SANDBOX}/state/dnsmasq_restarts")" = "1" ]
grep -q '^2 ' /tmp/merlinray_reload_backoff
# Expire backoff timestamp and clear fault -> watchdog heals proxy and deletes backoff state!
printf '2 1\n' > /tmp/merlinray_reload_backoff
rm -f "${SANDBOX}/state/fail_cdns"
/bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null
[ -f /jffs/configs/dnsmasq.d/merlinray.conf ]
[ ! -f /tmp/merlinray_reload_backoff ]
/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null
echo "  -> [PASS] Fault Injection I + P2-3: Watchdog enforced exponential reload backoff with zero repeated dnsmasq restarts and auto-healed on recovery."

# 10) Fault Injection J & K (P1-3b network command failure + P1-4b conflicting SHADOWSOCKS chain)
/bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null
[ ! -s "${SANDBOX}/state/cron" ]
touch "${SANDBOX}/state/fail_iptables"
if /bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1; then
	echo "[FAIL] P1-3b: start succeeded despite iptables failure!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/fail_iptables"
[ "$(dbus get mr_enable)" = "0" ]
[ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]

touch "${SANDBOX}/state/foreign_ss_chain"
if /bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1; then
	echo "[FAIL] P1-4b: start succeeded despite conflicting SHADOWSOCKS chain!" >&2
	exit 1
fi
rm -f "${SANDBOX}/state/foreign_ss_chain"
[ ! -f "${SANDBOX}/state/ssconfig_was_called" ]
echo "  -> [PASS] Fault Injection J & K (P1-3b / P1-4b): iptables failure rolled back & conflicting proxy refused without calling ssconfig.sh."

# 11) Real v1.0.1 -> broken v1.0.15 rollback + node switch in v1.0.1 + clean v1.0.1 -> v1.0.15 upgrade
prepare_historical_pkg "v1.0.1"
/bin/sh /tmp/merlinray/install.sh >/dev/null
/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null
[ "$(dbus get mr_version)" = "1.0.1" ]
kill -0 "$FOREIGN_PID"

prepare_v102_pkg
printf '#!/bin/sh\nexit 1\n' > /tmp/merlinray/bin/chinadns-ng
chmod 0755 /tmp/merlinray/bin/chinadns-ng
if /bin/sh /tmp/merlinray/install.sh >/dev/null 2>&1; then
	echo "[FAIL] Broken v1.0.15 upgrade unexpectedly returned 0!" >&2
	exit 1
fi
[ "$(dbus get mr_version)" = "1.0.1" ]
[ "$(dbus get mr_enable)" = "1" ]
kill -0 "$FOREIGN_PID"

prepare_v102_pkg
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(dbus get mr_version)" = "1.0.15" ]
[ -z "$(dbus get mr_rollback_reason)" ]
kill -0 "$FOREIGN_PID"
/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor >/dev/null
echo "  -> [PASS] Real v1.0.1 -> broken v1.0.15 staged rollback & clean v1.0.15 upgrade passed while preserving foreign PID ${FOREIGN_PID}."

# 11b) Zero-Python --doctor 4-layer split telemetry! (Mock servers run via explicit /host_usr_bin/python3 outside router PATH)
ln -sfn "$HOST_PY3" "${SANDBOX}/state/dnsmasq"
ln -sfn "$HOST_PY3" "${SANDBOX}/state/adguard"

"${SANDBOX}/state/dnsmasq" - "${SANDBOX}/state" >/dev/null 2>&1 <<'PY' &
import pathlib, socket, struct, sys, threading, time

state_dir = pathlib.Path(sys.argv[1])
front_flag = state_dir / "sim_front_alive"
front_flag.write_text("1")
dir_flag = state_dir / "sim_direct_alive"
dir_flag.write_text("1")
up_flag = state_dir / "sim_upstream_alive"
up_flag.write_text("1")
nodata_flag = state_dir / "sim_nodata"
zero_dir_flag = state_dir / "sim_zero_direct"
stale_split_flag = state_dir / "sim_stale_split"
stop_flag = state_dir / "sim_probe_stop"

def dns_qname(req):
    idx = 12
    parts = []
    while idx < len(req) and req[idx] != 0:
        ln = req[idx]
        parts.append(req[idx + 1:idx + 1 + ln].decode("ascii", errors="ignore"))
        idx += 1 + ln
    return ".".join(parts).lower(), idx + 5

def dns_reply(req, empty=False, zero_ip=False):
    _, qend = dns_qname(req)
    if empty:
        return req[:2] + struct.pack("!HHHHH", 0x8180, 1, 0, 0, 0) + req[12:qend]
    ip_bytes = b"\x00\x00\x00\x00" if zero_ip else socket.inet_aton("192.0.2.111")
    return req[:2] + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0) + req[12:qend] + b"\xc0\x0c" + struct.pack("!HHIH", 1, 1, 60, 4) + ip_bytes

def udp_srv(port, flag_file, role="front"):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", port))
    s.settimeout(0.2)
    while not stop_flag.exists():
        try:
            data, addr = s.recvfrom(2048)
        except socket.timeout:
            continue
        if flag_file is not None and not flag_file.exists():
            continue
        qn, _ = dns_qname(data)
        if role == "front" and stale_split_flag.exists() and (qn.endswith(".0rz.tw") or qn.endswith(".github.io")):
            continue
        is_empty = (role == "trust" and nodata_flag.exists())
        is_zero = (role == "direct" and zero_dir_flag.exists() and "qq.com" in qn)
        s.sendto(dns_reply(data, empty=is_empty, zero_ip=is_zero), addr)
    s.close()

def socks_srv(port):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("127.0.0.1", port))
    s.listen(8)
    s.settimeout(0.2)
    while not stop_flag.exists():
        try:
            c, _ = s.accept()
        except socket.timeout:
            continue
        with c:
            c.settimeout(1.0)
            try:
                c.recv(16)
                c.sendall(b"\x05\x00")
                c.recv(32)
                if not up_flag.exists():
                    c.sendall(b"\x05\x04\x00\x01\x00\x00\x00\x00\x00\x00")
                    continue
                c.sendall(b"\x05\x00\x00\x01\x7f\x00\x00\x01\x00\x35")
                lh = c.recv(2)
                q = c.recv(struct.unpack("!H", lh)[0])
                r = dns_reply(q, empty=nodata_flag.exists())
                c.sendall(struct.pack("!H", len(r)) + r)
            except OSError:
                pass
    s.close()

for fn, args in [(udp_srv, (19153, front_flag, "front")), (udp_srv, (19053, dir_flag, "direct")), (udp_srv, (17913, up_flag, "trust")), (socks_srv, (19456,))]:
    threading.Thread(target=fn, args=args, daemon=True).start()
(state_dir / "sim_probe_ready").write_text("1")
while not stop_flag.exists():
    time.sleep(0.1)
PY
SIM_PID=$!

"${SANDBOX}/state/adguard" - "${SANDBOX}/state" >/dev/null 2>&1 <<'PYADG' &
import pathlib, socket, struct, sys
state_dir = pathlib.Path(sys.argv[1])
stop_flag = state_dir / "sim_probe_stop"
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", 19154))
s.settimeout(0.2)
(state_dir / "sim_adg_ready").write_text("1")
while not stop_flag.exists():
    try:
        req, addr = s.recvfrom(2048)
    except socket.timeout:
        continue
    idx = 12
    while idx < len(req) and req[idx] != 0:
        idx += 1 + req[idx]
    qend = idx + 5
    s.sendto(req[:2] + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0) + req[12:qend] + b"\xc0\x0c" + struct.pack("!HHIH", 1, 1, 60, 4) + socket.inet_aton("192.0.2.111"), addr)
s.close()
PYADG
ADG_PID=$!

for _w in 1 2 3 4 5 6 7 8 9 10; do [ -f "${SANDBOX}/state/sim_probe_ready" ] && [ -f "${SANDBOX}/state/sim_adg_ready" ] && break; sleep 0.1; done
[ -f "${SANDBOX}/state/sim_probe_ready" ]
[ -f "${SANDBOX}/state/sim_adg_ready" ]

dbus set mr_mode="gfw"
DOC_UP="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -qx "ROUTING_MODE=gfw" <<<"$DOC_UP"
grep -qx "LOCAL_HEALTHY=1" <<<"$DOC_UP"
grep -qx "DNS_FRONT_OK=1" <<<"$DOC_UP"
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_UP"
grep -qx "DNS_TRUST_OK=1" <<<"$DOC_UP"
grep -qx "UPSTREAM_OK=1" <<<"$DOC_UP"
grep -qx "HEALTH_STATE=healthy" <<<"$DOC_UP"
grep -qx "HEALTHY=1" <<<"$DOC_UP"

# R1 regression: client DNS frontend (19153) down while 7913/direct/upstream are UP MUST report degraded_dns_frontend & exit non-zero!
rm -f "${SANDBOX}/state/sim_front_alive"
if DOC_FRONT_DOWN="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor returned 0 despite client DNS frontend outage!" >&2
	exit 1
fi
grep -qx "DNS_FRONT_OK=0" <<<"$DOC_FRONT_DOWN"
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_FRONT_DOWN"
grep -qx "DNS_TRUST_OK=1" <<<"$DOC_FRONT_DOWN"
grep -qx "UPSTREAM_OK=1" <<<"$DOC_FRONT_DOWN"
grep -qx "HEALTH_STATE=degraded_dns_frontend" <<<"$DOC_FRONT_DOWN"
grep -qx "HEALTHY=0" <<<"$DOC_FRONT_DOWN"
STAT_DOWN="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"DNS_FRONT_OK":"0"' <<<"$STAT_DOWN"
grep -q '"degraded":true' <<<"$STAT_DOWN"
# P3-8: verify mr_status.sh wrote to /tmp/merlinray_runtime_status.json instead of DBus mr_runtime_status
[ -s /tmp/merlinray_runtime_status.json ]
[ -z "$(dbus get mr_runtime_status)" ]
printf '1' > "${SANDBOX}/state/sim_front_alive"
STAT_UP="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"DNS_FRONT_OK":"1"' <<<"$STAT_UP"
grep -q '"degraded":false' <<<"$STAT_UP"

# R1b regression: custom third-party resolver owning frontend port (19154, comm=adguard) reports DNS_FRONT_OWNER=custom & unverified_probe!
if DOC_CUSTOM="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19154 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor returned 0 despite unverified custom third-party DNS owner!" >&2
	exit 1
fi
grep -qx "DNS_FRONT_OWNER=custom" <<<"$DOC_CUSTOM"
grep -qx "DNS_FRONT_OK=unverified" <<<"$DOC_CUSTOM"
grep -qx "HEALTH_STATE=unverified_probe" <<<"$DOC_CUSTOM"

# Direct DNS outage alone in gfw mode MUST report degraded_direct_dns & exit non-zero!
rm -f "${SANDBOX}/state/sim_direct_alive"
if DOC_DIR_DOWN="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor returned 0 in gfw mode despite DNS_DIRECT_OK=0!" >&2
	exit 1
fi
grep -qx "ROUTING_MODE=gfw" <<<"$DOC_DIR_DOWN"
grep -qx "DNS_FRONT_OK=1" <<<"$DOC_DIR_DOWN"
grep -qx "DNS_DIRECT_OK=0" <<<"$DOC_DIR_DOWN"
grep -qx "DNS_TRUST_OK=1" <<<"$DOC_DIR_DOWN"
grep -qx "UPSTREAM_OK=1" <<<"$DOC_DIR_DOWN"
grep -qx "HEALTH_STATE=degraded_direct_dns" <<<"$DOC_DIR_DOWN"
grep -qx "HEALTHY=0" <<<"$DOC_DIR_DOWN"

# In global mode (all DNS via trusted 7914 tunnel), direct DNS outage alone keeps HEALTH_STATE=healthy!
dbus set mr_mode="global"
DOC_GLOB_OK="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -qx "ROUTING_MODE=global" <<<"$DOC_GLOB_OK"
grep -qx "DNS_DIRECT_OK=0" <<<"$DOC_GLOB_OK"
grep -qx "HEALTH_STATE=healthy" <<<"$DOC_GLOB_OK"
grep -qx "HEALTHY=1" <<<"$DOC_GLOB_OK"

printf '1' > "${SANDBOX}/state/sim_direct_alive"
dbus set mr_mode="chn"

# Strict BusyBox-only PATH check (S6: zero GNU coreutils, zero curl success needed when nc/mkfifo SOCKS5 TCP DNS probe runs!)
NOPY_BIN="${SANDBOX}/nopy_bin"
mkdir -p "$NOPY_BIN"
BB_BIN="$(command -v busybox)"
for app in sh ash awk sed grep tr df dd od head tail readlink printf cat cut uname timeout true netstat sha256sum nslookup mkfifo nc rm sleep mkdir mv cp chmod date wc sort base64; do
	ln -sfn "$BB_BIN" "$NOPY_BIN/$app"
done
if command -v qemu-aarch64-static >/dev/null 2>&1; then
	ln -sfn "$(command -v qemu-aarch64-static)" "$NOPY_BIN/qemu-aarch64-static"
fi

DOC_NOPY_OK="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -qx "DNS_FRONT_OK=1" <<<"$DOC_NOPY_OK"
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_NOPY_OK"
grep -qx "DNS_TRUST_OK=1" <<<"$DOC_NOPY_OK"
grep -qx "UPSTREAM_OK=1" <<<"$DOC_NOPY_OK"
grep -qx "HEALTH_STATE=healthy" <<<"$DOC_NOPY_OK"
grep -qx "HEALTHY=1" <<<"$DOC_NOPY_OK"

# P2-D regression (zeroanswer): A=0.0.0.0 on direct DNS MUST be rejected by BusyBox nslookup!
printf '1' > "${SANDBOX}/state/sim_zero_direct"
if DOC_ZERO_BB="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] BusyBox --doctor accepted A=0.0.0.0 as healthy!" >&2
	exit 1
fi
grep -qx "DNS_DIRECT_OK=0" <<<"$DOC_ZERO_BB"
grep -qx "HEALTH_STATE=degraded_direct_dns" <<<"$DOC_ZERO_BB"
rm -f "${SANDBOX}/state/sim_zero_direct"

# R3 regression: NOERROR empty DNS answer (ANCOUNT=0) on 7913 & SOCKS5 TCP DNS MUST be rejected!
printf '1' > "${SANDBOX}/state/sim_nodata"
if DOC_NODATA="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] BusyBox --doctor accepted NOERROR empty DNS answer as healthy!" >&2
	exit 1
fi
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_NODATA"
grep -qx "DNS_TRUST_OK=0" <<<"$DOC_NODATA"
grep -qx "HEALTH_STATE=degraded_upstream" <<<"$DOC_NODATA"
grep -qx "HEALTHY=0" <<<"$DOC_NODATA"
rm -f "${SANDBOX}/state/sim_nodata"

# Point CDNS probe to closed port 17999 while direct DNS & SOCKS5 TCP DNS succeed: BusyBox nslookup MUST fail DNS_TRUST_OK=0!
if DOC_NOPY_BAD="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17999 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] BusyBox --doctor returned 0 despite dead 7913 port!" >&2
	exit 1
fi
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_NOPY_BAD"
grep -qx "DNS_TRUST_OK=0" <<<"$DOC_NOPY_BAD"
grep -qx "UPSTREAM_OK=1" <<<"$DOC_NOPY_BAD"
grep -qx "HEALTH_STATE=degraded_upstream" <<<"$DOC_NOPY_BAD"
grep -qx "HEALTHY=0" <<<"$DOC_NOPY_BAD"

# Upstream loss (pure BusyBox SOCKS5 TCP DNS probe + failed curl fallback -> UPSTREAM_OK=0)
cat > "$NOPY_BIN/curl" <<'MOCURL'
#!/bin/sh
exit 1
MOCURL
chmod 0755 "$NOPY_BIN/curl"
rm -f "${SANDBOX}/state/sim_upstream_alive"
if DOC_DOWN="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor returned 0 despite upstream outage!" >&2
	exit 1
fi
grep -qx "LOCAL_HEALTHY=1" <<<"$DOC_DOWN"
grep -qx "DNS_FRONT_OK=1" <<<"$DOC_DOWN"
grep -qx "DNS_DIRECT_OK=1" <<<"$DOC_DOWN"
grep -qx "DNS_TRUST_OK=0" <<<"$DOC_DOWN"
grep -qx "UPSTREAM_OK=0" <<<"$DOC_DOWN"
grep -qx "HEALTH_STATE=degraded_upstream" <<<"$DOC_DOWN"
grep -qx "HEALTHY=0" <<<"$DOC_DOWN"

# Without nslookup/dig, --doctor MUST report unverified_probe instead of false healthy!
printf '1' > "${SANDBOX}/state/sim_upstream_alive"
rm -f "$NOPY_BIN/nslookup"
if DOC_UNVER="$(PATH="${SANDBOX}/mocks:${NOPY_BIN}" MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] Tool-less --doctor returned 0 instead of unverified_probe!" >&2
	exit 1
fi
grep -qx "DNS_TRUST_OK=unverified" <<<"$DOC_UNVER"
grep -qx "HEALTH_STATE=unverified_probe" <<<"$DOC_UNVER"
grep -qx "HEALTHY=0" <<<"$DOC_UNVER"

# R2 regression: persistent dnsmasq restart failure on stop MUST return non-zero, refuse false recovery log, and mark dns_restore_failed!
touch "${SANDBOX}/state/fail_dnsmasq"
STOP_OUT=""
if STOP_OUT="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_config.sh stop 2>&1)"; then
	echo "[FAIL] mr_config.sh stop returned 0 despite persistent fail_dnsmasq!" >&2
	exit 1
fi
if printf '%s\n' "$STOP_OUT" | grep -q "已恢复原厂直连 DNS"; then
	echo "[FAIL] mr_config.sh stop falsely claimed direct DNS recovery!" >&2
	exit 1
fi
[ "$(dbus get mr_enable)" = "0" ]
[ "$(dbus get mr_dns_restore_failed)" = "1" ]
rm -f "${SANDBOX}/state/sim_front_alive"
if DOC_STOP_FAIL="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor returned 0 after failed DNS restore on stop!" >&2
	exit 1
fi
grep -qx "HEALTH_STATE=dns_restore_failed" <<<"$DOC_STOP_FAIL"
grep -qx "HEALTHY=0" <<<"$DOC_STOP_FAIL"
rm -f "${SANDBOX}/state/fail_dnsmasq"
printf '1' > "${SANDBOX}/state/sim_front_alive"
DOC_STOP_REC="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -qx "HEALTH_STATE=disabled" <<<"$DOC_STOP_REC"
grep -qx "HEALTHY=1" <<<"$DOC_STOP_REC"

# P1-A regression (stale53): plain domains resolve on 19153 while gfwlist domains drop on 19153 and resolve on 19053 -> MUST flag dns_restore_failed!
printf '1' > "${SANDBOX}/state/sim_stale_split"
if DOC_STALE="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] Disabled --doctor missed stale gfwlist forwarder!" >&2
	exit 1
fi
grep -qx "DNS_FRONT_OK=0" <<<"$DOC_STALE"
grep -qx "HEALTH_STATE=dns_restore_failed" <<<"$DOC_STALE"
grep -qx "HEALTHY=0" <<<"$DOC_STALE"
rm -f "${SANDBOX}/state/sim_stale_split"

# v1.0.11 regressions: (a) wdbudget reset on healthy --doctor, (b) legacy_disabled_dns_ok vs local_fault, (c) dual-layer allowInsecure rejection
printf '3\n' >/tmp/merlinray_front_wd_tries
printf '100\n' >/tmp/merlinray_front_wd_ts
DOC_WDRST="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"
grep -qx "HEALTH_STATE=disabled" <<<"$DOC_WDRST"
[ ! -f /tmp/merlinray_front_wd_tries ]
[ ! -f /tmp/merlinray_front_wd_ts ]

mv /koolshare/merlinray/bin/xray /koolshare/merlinray/bin/xray.bak
mv /koolshare/merlinray/bin/chinadns-ng /koolshare/merlinray/bin/chinadns-ng.bak
if DOC_FAULT="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] Missing private binaries did not fail --doctor!" >&2
	exit 1
fi
grep -qx "LEGACY_LAYOUT=0" <<<"$DOC_FAULT"
grep -qx "HEALTH_STATE=local_fault" <<<"$DOC_FAULT"

dbus set mr_version="1.0.0"
dbus set mr_rollback_reason="legacy_dns_unhealthy:1.0.0:dns_restore_failed"
if DOC_LEG="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] Quarantined legacy 1.0.0 layout unexpectedly returned 0!" >&2
	exit 1
fi
grep -qx "DNS_FRONT_OK=1" <<<"$DOC_LEG"
grep -qx "LEGACY_LAYOUT=1" <<<"$DOC_LEG"
grep -qx "HEALTH_STATE=legacy_disabled_dns_ok" <<<"$DOC_LEG"
[ "$(dbus get mr_rollback_reason)" = "legacy_dns_unhealthy:1.0.0" ]
mv /koolshare/merlinray/bin/xray.bak /koolshare/merlinray/bin/xray
mv /koolshare/merlinray/bin/chinadns-ng.bak /koolshare/merlinray/bin/chinadns-ng
dbus set mr_version="1.0.15"
dbus remove mr_rollback_reason

PREV_XRAY_SHA_TLS="$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')"
PREV_SUB_URL="$(dbus get mr_sub_url)"
dbus remove mr_sub_url
dbus set mr_manual_uris="vless://11111111-1111-1111-1111-111111111111@198.51.100.44:443?encryption=none&security=tls&sni=example.com&allowInsecure=1#BadVless"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] mr_sub.sh sync accepted allowInsecure=1 URI!" >&2
	exit 1
fi
dbus remove mr_manual_uris
[ -n "$PREV_SUB_URL" ] && dbus set mr_sub_url="$PREV_SUB_URL"
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$PREV_XRAY_SHA_TLS" ]

cp /koolshare/merlinray/nodes.tsv /tmp/nodes.clean.bak
printf '99\tvmess\tBadLegacyRow\t198.51.100.45\t443\t{"tag":"proxy","protocol":"vmess","settings":{"vnext":[{"address":"198.51.100.45","port":443,"users":[{"id":"11111111-1111-1111-1111-111111111111","alterId":0,"security":"auto"}]}]},"streamSettings":{"network":"ws","security":"tls","tlsSettings":{"serverName":"example.com","allowInsecure":true}}}\n' >>/koolshare/merlinray/nodes.tsv
if /bin/sh /koolshare/scripts/mr_sub.sh select 99 >/dev/null 2>&1; then
	echo "[FAIL] mr_sub.sh select accepted legacy allowInsecure:true row!" >&2
	exit 1
fi
if /bin/sh /koolshare/scripts/mr_sub.sh select 888 >/dev/null 2>&1; then
	echo "[FAIL] mr_sub.sh select silently fell back on nonexistent node 888!" >&2
	exit 1
fi
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$PREV_XRAY_SHA_TLS" ]
mv /tmp/nodes.clean.bak /koolshare/merlinray/nodes.tsv

# RPC select verification (S4 fp + ver + uid)
CUR_ACT_BEFORE="$(dbus get mr_active_node)"
dbus set mr_select_target="2"
if /bin/sh /koolshare/scripts/mr_sub.sh 901 select >/dev/null 2>&1; then
	echo "[FAIL] Unversioned RPC select was not rejected!" >&2
	exit 1
fi
[ "$(dbus get mr_active_node)" = "$CUR_ACT_BEFORE" ]
[ -z "$(dbus get mr_select_target)" ]

dbus set mr_select_target="2"
dbus set mr_select_ver="v1:0000000000000000"
dbus set mr_select_uid="u1:0000000000000000"
if /bin/sh /koolshare/scripts/mr_sub.sh 902 select >/dev/null 2>&1; then
	echo "[FAIL] Stale-version RPC select was not rejected!" >&2
	exit 1
fi
[ "$(dbus get mr_active_node)" = "$CUR_ACT_BEFORE" ]
[ -z "$(dbus get mr_select_target)$(dbus get mr_select_ver)$(dbus get mr_select_uid)" ]

STAT_DRF_JSON="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"dns_restore_failed":"0"' <<<"$STAT_DRF_JSON"

dbus set mr_select_target="2"
dbus set mr_select_ver="s1:1=vless/JMS-s3-Reality/443|2=vmess/JMS-LA-VMess/443|3=ss/JMS-s1-SS/1443"
dbus set mr_select_uid="m1:vmess/JMS-LA-VMess/443"
if /bin/sh /koolshare/scripts/mr_sub.sh 903 select >/dev/null 2>&1; then
	echo "[FAIL] Display-only s1:/m1: RPC select was not rejected!" >&2
	exit 1
fi
[ "$(dbus get mr_active_node)" = "$CUR_ACT_BEFORE" ]

dbus remove mr_node_list_ver
/bin/sh /koolshare/scripts/mr_sub.sh hydrate_meta >/dev/null
case "$(dbus get mr_node_list_ver)" in
	v1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]) ;;
	*) echo "[FAIL] hydrate_meta did not generate v1:<16-hex> mr_node_list_ver!" >&2; exit 1 ;;
esac
grep -q '"uid":"u1:' <<<"$(dbus get mr_node_list)"
grep -q '"fp":"' <<<"$(dbus get mr_node_list)"

PRE_DBFAIL_SHA="$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')"
PRE_DBFAIL_ID="$(dbus get mr_active_node)"
PRE_DBFAIL_NAME="$(dbus get mr_active_name)"
ROW2_UID="$("$HOST_PY3" -c 'import json,sys; rows=json.loads(sys.argv[1]); print([r["uid"] for r in rows if str(r["id"])=="2"][0])' "$(dbus get mr_node_list)")"
ROW2_FP="$("$HOST_PY3" -c 'import json,sys; rows=json.loads(sys.argv[1]); print([r["fp"] for r in rows if str(r["id"])=="2"][0])' "$(dbus get mr_node_list)")"

# S4: Mismatched mr_select_fp MUST be rejected even when row id, ver, and uid match!
dbus set mr_select_target="2"
dbus set mr_select_ver="$(dbus get mr_node_list_ver)"
dbus set mr_select_uid="$ROW2_UID"
dbus set mr_select_fp="0000000000000000000000000000000000000000000000000000000000000000"
if /bin/sh /koolshare/scripts/mr_sub.sh 904 select >/dev/null 2>&1; then
	echo "[FAIL] S4: RPC select accepted mismatched mr_select_fp!" >&2
	exit 1
fi
[ "$(dbus get mr_active_node)" = "$PRE_DBFAIL_ID" ]

# S2: Atomic mr_active_state DBus write failure rollback
dbus set mr_select_target="2"
dbus set mr_select_ver="$(dbus get mr_node_list_ver)"
dbus set mr_select_uid="$ROW2_UID"
dbus set mr_select_fp="$ROW2_FP"
printf 'mr_active_state' > "${SANDBOX}/state/fail_dbus_key"
if /bin/sh /koolshare/scripts/mr_sub.sh 904 select >/dev/null 2>&1; then
	echo "[FAIL] RPC select returned 0 despite failed mr_active_state DBus write!" >&2
	exit 1
fi
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$PRE_DBFAIL_SHA" ]
[ "$(dbus get mr_active_node)" = "$PRE_DBFAIL_ID" ]
[ "$(dbus get mr_active_name)" = "$PRE_DBFAIL_NAME" ]

# Re-enable and verify --doctor ACTIVE_NODE_MATCH=0 on artificial DBus row desync + stop reclaims orphan empty /tmp/merlinray_tx.lock
printf '1' > "${SANDBOX}/state/sim_upstream_alive"
/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null
dbus set mr_active_node="2"
if DOC_SPLIT="$(MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 MR_PROBE_DIRECT_HOST=127.0.0.1 MR_PROBE_DIRECT_PORT=19053 MR_PROBE_CDNS_PORT=17913 MR_PROBE_SOCKS_PORT=19456 /bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then
	echo "[FAIL] --doctor missed mr_active_node vs mr_active_state/xray.json split-brain!" >&2
	exit 1
fi
grep -qx "ACTIVE_NODE_MATCH=0" <<<"$DOC_SPLIT"
grep -qx "HEALTH_STATE=local_fault" <<<"$DOC_SPLIT"
dbus set mr_active_node="$PRE_DBFAIL_ID"

mkdir -p /tmp/merlinray_tx.lock
rm -f /tmp/merlinray_tx.lock/pid
LOCK_T0="$(date +%s)"
MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null
LOCK_T1="$(date +%s)"
[ ! -d /tmp/merlinray_tx.lock ]
[ $((LOCK_T1 - LOCK_T0)) -lt 10 ]
[ "$(dbus get mr_enable)" = "0" ]

# (24) BusyBox flock wrapper supporting -n/-u on FD but rejecting -w across sync, start, and stop
REAL_FLOCK_BIN="$(command -v flock)"
cat > "${SANDBOX}/mocks/flock" <<EOF
#!/bin/sh
for fa in "\$@"; do
	case "\$fa" in
		-w*|--wait*) echo "flock: invalid option -- 'w'" >&2; exit 1 ;;
	esac
done
exec "${REAL_FLOCK_BIN}" "\$@"
EOF
chmod 0755 "${SANDBOX}/mocks/flock"
hash -r
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null
[ "$(dbus get mr_enable)" = "1" ]

# (25) disk_lag: switch to #2, overwrite disk xray.json with #1's valid config while Xray PID + .live run #2 -> sync keeps #2 & PID!
SAVED_NODE1_CFG="${SANDBOX}/state/saved_node1.json"
SAVED_NODE1_AS="$(dbus get mr_active_state)"
"${REAL_CP}" -f /koolshare/merlinray/xray.json "$SAVED_NODE1_CFG"
/bin/sh /koolshare/scripts/mr_sub.sh select 2 >/dev/null
[ "$(dbus get mr_active_node)" = "2" ]
NODE2_XPID="$(sed -n '1p' /var/run/merlinray_xray.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_xray.pid)"
NODE2_LOAD_SHA="$(dbus get mr_loaded_cfg_hash)"
"${REAL_CP}" -f "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
if ! SYNC_DL_OUT="$(/bin/sh /koolshare/scripts/mr_sub.sh sync 2>&1)"; then
	printf '%s\n' "$SYNC_DL_OUT" >&2
	exit 1
fi
[ "$(dbus get mr_active_node)" = "2" ]
[ "$(dbus get mr_loaded_cfg_hash)" = "$NODE2_LOAD_SHA" ]
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$NODE2_LOAD_SHA" ]
[ "$(sed -n '1p' /var/run/merlinray_xray.pid 2>/dev/null || sed -n '1p' /tmp/merlinray_xray.pid)" = "$NODE2_XPID" ]

# (25b) Losing runtime record (.live) means UNKNOWN identity: preserve live daemons untouched!
NODE2_CPID="$(cat /var/run/merlinray_cdns.pid 2>/dev/null || cat /tmp/merlinray_cdns.pid)"
LIVE_FILE=/var/run/merlinray_xray.live
[ -s "$LIVE_FILE" ] || LIVE_FILE=/tmp/merlinray_xray.live
[ -s "$LIVE_FILE" ]
[ "$(awk '{print NF}' "$LIVE_FILE")" = "7" ]
mv "$LIVE_FILE" "$LIVE_FILE.saved"
dbus remove mr_loaded_cfg_hash
"${REAL_CP}" -f "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
for hook in watchdog nat; do
	if /bin/sh /koolshare/scripts/mr_config.sh "$hook" >/dev/null 2>&1; then
		echo "[FAIL] $hook unexpectedly accepted unverified runtime identity" >&2
		exit 1
	fi
	kill -0 "$NODE2_XPID" "$NODE2_CPID"
	[ "$(cat /var/run/merlinray_xray.pid 2>/dev/null || cat /tmp/merlinray_xray.pid)" = "$NODE2_XPID" ]
	[ "$(dbus get mr_enable)" = 1 ] && [ "$(dbus get mr_active_node)" = 2 ] || exit 1
	[ -z "$(dbus get mr_loaded_cfg_hash)" ]
	cmp "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
done

# (25c) Manual sync while .live is missing recovers only the choices table without touching live Xray or xray.json.
TABLE=/koolshare/merlinray/nodes.tsv
CHOICE_VER="$(dbus get mr_node_list_ver)"
[ -s "$TABLE" ] && [ -n "$CHOICE_VER" ] || exit 1
"${REAL_CP}" "$TABLE" "${SANDBOX}/state/choices.tsv"
rm -f "$TABLE" /tmp/.merlinray_table_ver
dbus remove mr_node_list_ver
/bin/sh /koolshare/scripts/mr_sub.sh 905 sync >/dev/null
cmp "$TABLE" "${SANDBOX}/state/choices.tsv"
[ "$(dbus get mr_node_list_ver)" = "$CHOICE_VER" ]
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
[ "$(dbus get mr_node_list_ver)" = "$(/bin/sh /koolshare/scripts/mr_sub.sh table_ver)" ]
[ "$(dbus get mr_active_node)" = 2 ]
[ -z "$(dbus get mr_loaded_cfg_hash)" ]
[ ! -e "$LIVE_FILE" ]
cmp "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json

# (25d) NAT hook & frontend DNS self-heal even while node identity is UNKNOWN.
iptables -t nat -D PREROUTING -p tcp -j MERLINRAY
! grep -qx PREROUTING_HOOK "${SANDBOX}/state/iptables.chains" || exit 1
/bin/sh /koolshare/scripts/mr_config.sh nat >/dev/null 2>&1 || true
[ "$(grep -cx PREROUTING_HOOK "${SANDBOX}/state/iptables.chains")" = 1 ]
rm -f "${SANDBOX}/state/sim_front_alive"
touch "${SANDBOX}/state/recover_front"
MR_PROBE_FRONT_PORT=19153 MR_ENFORCE_NET_PROBE=1 /bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null 2>&1 || true
[ ! -f "${SANDBOX}/state/recover_front" ]
[ -s "${SANDBOX}/state/sim_front_alive" ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
[ -z "$(dbus get mr_loaded_cfg_hash)" ]
cmp "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
echo "  -> [PASS] Manual list recovery, frontend DNS and NAT stayed independent of node identity."

# Under S1, even if mr_loaded_cfg_hash is set in DBus while .live is missing, runtime identity stays UNKNOWN (running:false) and never trusts stale disk!
dbus set mr_loaded_cfg_hash="$NODE2_LOAD_SHA"
rm -f "$TABLE" /tmp/.merlinray_table_ver
dbus remove mr_node_list_ver
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
cmp "$TABLE" "${SANDBOX}/state/choices.tsv"
cmp "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
[ "$(dbus get mr_loaded_cfg_hash)" = "$NODE2_LOAD_SHA" ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
dbus remove mr_loaded_cfg_hash
mv "$LIVE_FILE.saved" "$LIVE_FILE"
/bin/sh /koolshare/scripts/mr_config.sh watchdog >/dev/null
[ "$(dbus get mr_loaded_cfg_hash)" = "$NODE2_LOAD_SHA" ]
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$NODE2_LOAD_SHA" ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
echo "  -> [PASS] Missing runtime receipt preserved both daemons, and restoring .live healed all caches to node 2."

# (25e) A 7-field receipt with the correct config/fp ($3/$4) but a different alias ($5) is rejected by --doctor and mr_status.sh (I3)!
"${REAL_CP}" "$LIVE_FILE" "$LIVE_FILE.saved"
WRONG_LABEL="$(printf 'unrelated alias' | sha256sum | awk '{print $1}')"
awk -v label="$WRONG_LABEL" '{$5=label; print}' "$LIVE_FILE.saved" > "$LIVE_FILE"
if LABEL_DOC="$(/bin/sh "${ROOT_DIR}/sh/install.sh" --doctor)"; then exit 1; fi
grep -qx 'ACTIVE_NODE_MATCH=0' <<<"$LABEL_DOC"
grep -qx 'HEALTHY=0' <<<"$LABEL_DOC"
LABEL_STATUS="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -q '"running":false' <<<"$LABEL_STATUS"
grep -q '"cfg_synced":false' <<<"$LABEL_STATUS"
mv "$LIVE_FILE.saved" "$LIVE_FILE"
echo "  -> [PASS] Doctor and panel rejected a mismatched 7-field runtime alias label."

# (25f) No live receipt or table. DBus names A while disk and loaded hash are B -> running:false, cron stops, manual sync publishes choices only.
mrsub=/koolshare/scripts/mr_sub.sh
mrctl=/koolshare/scripts/mr_config.sh
save_keys="mr_active_state mr_active_node mr_active_name mr_active_host mr_active_fp"
for key in $save_keys; do dbus get "$key" >"${SANDBOX}/state/held-$key"; done
mv "$LIVE_FILE" "$LIVE_FILE.saved"
dbus set mr_active_node=1
dbus set mr_active_fp="$(printf 'wrong'|sha256sum|awk '{print $1}')"
STATUS_NOW="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
for flag in '"running":false' '"runtime_ready":true' '"cfg_synced":false'; do grep -Fq "$flag" <<<"$STATUS_NOW"; done
rm -f "$TABLE" /tmp/.merlinray_table_ver
dbus set mr_auto_sync=1
if /bin/sh "$mrsub" cron; then exit 1; fi
[ ! -e "$TABLE" ]
/bin/sh "$mrsub" 908 sync >/dev/null
[ -s "$TABLE" ]
[ "$(dbus get mr_active_node)" = 1 ]
[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$NODE2_LOAD_SHA" ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
echo "  -> [PASS] Missing table with stale active fingerprint kept both daemons."

# (25g) An intact 7-field .live receipt wins over a full disk + atomic mr_active_state generation rollback!
mv "$LIVE_FILE.saved" "$LIVE_FILE"
for action in hydrate_meta migrate_schema; do
	"${REAL_CP}" -f "$SAVED_NODE1_CFG" /koolshare/merlinray/xray.json
	dbus set mr_active_state="$SAVED_NODE1_AS"
	dbus set mr_active_node=1
	if [ "$action" = hydrate_meta ]; then
		dbus set mr_loaded_cfg_hash="$(sha256sum "$SAVED_NODE1_CFG" | awk '{print $1}')"
	else
		dbus remove mr_loaded_cfg_hash
	fi
	/bin/sh "$mrsub" "$action" >/dev/null
	for key in mr_active_node mr_active_name mr_active_host mr_active_fp; do
		[ "$(dbus get "$key")" = "$(cat "${SANDBOX}/state/held-$key")" ]
	done
	[ "$(dbus get mr_loaded_cfg_hash)" = "$NODE2_LOAD_SHA" ]
	[ "$(sha256sum /koolshare/merlinray/xray.json | awk '{print $1}')" = "$NODE2_LOAD_SHA" ]
	kill -0 "$NODE2_XPID" "$NODE2_CPID"
done
echo "  -> [PASS] Hydration and migration healed full disk + atomic mr_active_state rollback from .live."

# (25h) Failed ipset preparation cannot detach the working hook.
touch "${SANDBOX}/state/fail_ipset"
if /bin/sh "$mrctl" nat >/dev/null 2>&1; then exit 1; fi
rm -f "${SANDBOX}/state/fail_ipset"
[ "$(grep -cx PREROUTING_HOOK "${SANDBOX}/state/iptables.chains")" = 1 ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
echo "  -> [PASS] Set preparation failure left the existing NAT hook attached."

# (26) S8(a) Keep-Alive Reselect + required_loss + (27) list_loss:
# Removing active node #2 while live proxy is running MUST keep NODE2_XPID & NODE2_CPID alive, set reselect_required,
# report running:false + runtime_ready:true (zero false row highlight), refuse silent row-1 fallback, and refuse cold start once stopped!
printf '%s\n%s\n' "$VLESS_ROTATED" "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
printf 'mr_reselect_required' > "${SANDBOX}/state/fail_dbus_key"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] required_loss first sync unexpectedly returned 0!" >&2
	exit 1
fi
[ -f /koolshare/merlinray/reselect_required ]
[ "$(dbus get mr_enable)" = "1" ]
kill -0 "$NODE2_XPID" "$NODE2_CPID"
S8A_STAT="$(/bin/sh /koolshare/scripts/mr_status.sh probe fast)"
grep -Fq '"running":false' <<<"$S8A_STAT"
grep -Fq '"runtime_ready":true' <<<"$S8A_STAT"
grep -Fq '"reselect_required":"1"' <<<"$S8A_STAT"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] required_loss second sync auto-selected row 1 without user choice!" >&2
	exit 1
fi
kill -0 "$NODE2_XPID" "$NODE2_CPID"
# If stopped while reselect_required=1, cold start MUST still be refused until explicit node selection!
MR_ENFORCE_NET_PROBE=1 MR_PROBE_FRONT_PORT=19153 /bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null
if /bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1; then
	echo "[FAIL] required_loss cold start succeeded without explicit node selection!" >&2
	exit 1
fi
/bin/sh /koolshare/scripts/mr_sub.sh select 1 >/dev/null
[ ! -f /koolshare/merlinray/reselect_required ]
[ -z "$(dbus get mr_reselect_required)" ]
echo "  -> [PASS] S8(a) Keep-Alive Reselect: Live tunnel stayed uninterrupted on node removal, reported running:false + reselect_required:1, and refused cold start until explicit select."

printf '%s\n' "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/sub.b64"
printf 'mr_node_list' > "${SANDBOX}/state/fail_dbus_key"
if /bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null 2>&1; then
	echo "[FAIL] list_loss sync unexpectedly returned 0!" >&2
	exit 1
fi
[ -z "$(dbus get mr_node_list_ver)" ]
rm -f "${SANDBOX}/mocks/flock"
hash -r

# (29) P2-6 RSA-2048 OpenSSL update signature verification & tamper rejection on mr_update.sh and sh/install.sh!
if [ -s "${ROOT_DIR}/dist/version.json.sig" ] && [ -s "${ROOT_DIR}/dist/sha256sum.txt.sig" ]; then
	DL_MIRROR="${SANDBOX}/state/dl_mirror"
	mkdir -p "${DL_MIRROR}/v1.0.15" "${DL_MIRROR}/latest" "${DL_MIRROR}/v1.0.1"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/version.json" "${DL_MIRROR}/version.json"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/version.json.sig" "${DL_MIRROR}/version.json.sig"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt" "${DL_MIRROR}/v1.0.15/sha256sum.txt"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt.sig" "${DL_MIRROR}/v1.0.15/sha256sum.txt.sig"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" "${DL_MIRROR}/v1.0.15/merlinray_hnd_v8.tar.gz"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt" "${DL_MIRROR}/latest/sha256sum.txt"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt.sig" "${DL_MIRROR}/latest/sha256sum.txt.sig"
	"${REAL_CP}" -f "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" "${DL_MIRROR}/latest/merlinray_hnd_v8.tar.gz"
	"${REAL_CP}" -f "${SANDBOX}/releases/v1.0.1/sha256sum.txt" "${DL_MIRROR}/v1.0.1/sha256sum.txt"
	"${REAL_CP}" -f "${SANDBOX}/releases/v1.0.1/merlinray_hnd_v8.tar.gz" "${DL_MIRROR}/v1.0.1/merlinray_hnd_v8.tar.gz"

	# Tampered version.json MUST be rejected by mr_update.sh!
	dbus set mr_version="1.0.13"
	sed 's/"1.0.15"/"1.0.99"/' "${ROOT_DIR}/dist/version.json" > "${DL_MIRROR}/version.json"
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null 2>&1; then
		echo "[FAIL] P2-6: mr_update.sh accepted tampered version.json!" >&2
		exit 1
	fi
	[ "$(dbus get mr_version)" = "1.0.13" ]
	"${REAL_CP}" -f "${ROOT_DIR}/dist/version.json" "${DL_MIRROR}/version.json"

	# Missing sha256sum.txt.sig on v1.0.15 MUST be rejected by both mr_update.sh and sh/install.sh!
	mv "${DL_MIRROR}/v1.0.15/sha256sum.txt.sig" "${DL_MIRROR}/v1.0.15/sha256sum.txt.sig.bak"
	mv "${DL_MIRROR}/latest/sha256sum.txt.sig" "${DL_MIRROR}/latest/sha256sum.txt.sig.bak"
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null 2>&1; then
		echo "[FAIL] P2-6: mr_update.sh accepted unsigned v1.0.15 sha256sum.txt!" >&2
		exit 1
	fi
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" >/dev/null 2>&1; then
		echo "[FAIL] P2-6: sh/install.sh accepted unsigned latest sha256sum.txt!" >&2
		exit 1
	fi
	mv "${DL_MIRROR}/v1.0.15/sha256sum.txt.sig.bak" "${DL_MIRROR}/v1.0.15/sha256sum.txt.sig"
	mv "${DL_MIRROR}/latest/sha256sum.txt.sig.bak" "${DL_MIRROR}/latest/sha256sum.txt.sig"

	# Valid RSA-2048 signed upgrade succeeds cleanly!
	MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null
	[ "$(dbus get mr_version)" = "1.0.15" ]
	inject_sandbox_shims "/koolshare/merlinray/bin" "1"
	echo "  -> [PASS] P2-6 RSA-2048 Release Signing: Tampered & unsigned manifests rejected; signed v1.0.15 upgrade verified."

	# (30) A1 Anti-Rollback: Feeding validly signed v1.0.15 manifest when mr_version=1.0.16 MUST be rejected non-zero and preserve mr_version=1.0.16!
	dbus set mr_version="1.0.16"
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null 2>&1; then
		echo "[FAIL] A1: mr_update.sh allowed downgrade from 1.0.16 to signed 1.0.15!" >&2
		exit 1
	fi
	[ "$(dbus get mr_version)" = "1.0.16" ]
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" >/dev/null 2>&1; then
		echo "[FAIL] A1: sh/install.sh allowed downgrade from 1.0.16 to signed 1.0.15!" >&2
		exit 1
	fi
	[ "$(dbus get mr_version)" = "1.0.16" ]
	# Same-version upgrade returns 0 without re-running installer
	dbus set mr_version="1.0.15"
	MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null
	MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" >/dev/null
	[ "$(dbus get mr_version)" = "1.0.15" ]
	echo "  -> [PASS] A1 Anti-Rollback: Signed 1.0.15 manifest rejected when mr_version=1.0.16 (mr_version preserved), and equal-version returned 0."

	# (31) A2 Legacy Pinned Manifest SHA-256: Altering 1 byte in v1.0.1 sha256sum.txt MUST reject rollback 1.0.1!
	printf '\n' >> "${DL_MIRROR}/v1.0.1/sha256sum.txt"
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh rollback 1.0.1 >/dev/null 2>&1; then
		echo "[FAIL] A2: mr_update.sh accepted 1-byte-modified v1.0.1 sha256sum.txt!" >&2
		exit 1
	fi
	[ "$(dbus get mr_version)" = "1.0.15" ]
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" --rollback 1.0.1 >/dev/null 2>&1; then
		echo "[FAIL] A2: sh/install.sh accepted 1-byte-modified v1.0.1 sha256sum.txt!" >&2
		exit 1
	fi
	[ "$(dbus get mr_version)" = "1.0.15" ]
	"${REAL_CP}" -f "${SANDBOX}/releases/v1.0.1/sha256sum.txt" "${DL_MIRROR}/v1.0.1/sha256sum.txt"
	echo "  -> [PASS] A2 Legacy Pinned Manifests: 1-byte-tampered v1.0.1 sha256sum.txt rejected by both mr_update.sh and sh/install.sh."

	# (32) A3 Curl-Only Manifest Transport: Failing curl with an accounting wget stub MUST fail upgrade/rollback with 0 wget calls on manifests!
	dbus set mr_version="1.0.13"
	rm -f "${SANDBOX}/state/wget_calls.log"
	cat > "${SANDBOX}/mocks/curl" <<'EOF_MCURL'
#!/bin/sh
exit 60
EOF_MCURL
	cat > "${SANDBOX}/mocks/wget" <<EOF_MWGET
#!/bin/sh
printf '%s\n' "\$*" >> "${SANDBOX}/state/wget_calls.log"
exit 0
EOF_MWGET
	chmod 0755 "${SANDBOX}/mocks/curl" "${SANDBOX}/mocks/wget"
	hash -r
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >/dev/null 2>&1; then
		echo "[FAIL] A3: mr_update.sh upgrade succeeded despite failing curl!" >&2
		exit 1
	fi
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh rollback 1.0.1 >/dev/null 2>&1; then
		echo "[FAIL] A3: mr_update.sh rollback succeeded despite failing curl!" >&2
		exit 1
	fi
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" >/dev/null 2>&1; then
		echo "[FAIL] A3: sh/install.sh upgrade succeeded despite failing curl!" >&2
		exit 1
	fi
	if MERLINV2RAY_DL_BASE="file://${DL_MIRROR}" /bin/sh "${ROOT_DIR}/sh/install.sh" --rollback 1.0.1 >/dev/null 2>&1; then
		echo "[FAIL] A3: sh/install.sh rollback succeeded despite failing curl!" >&2
		exit 1
	fi
	if [ -s "${SANDBOX}/state/wget_calls.log" ]; then
		echo "[FAIL] A3: wget stub was invoked during manifest/signature download: $(cat "${SANDBOX}/state/wget_calls.log")" >&2
		exit 1
	fi
	rm -f "${SANDBOX}/mocks/curl" "${SANDBOX}/mocks/wget"
	hash -r
	dbus set mr_version="1.0.15"
	echo "  -> [PASS] A3 Curl-Only Manifest Transport: Failing curl aborted cleanly with 0 wget calls across all manifest & signature files."
fi

# B4 Backend E2E check: legacy mr_sub_url+mr_manual_uris migration into mr_sources, multi-URL fetch, JSON outbounds (scrub + real xray run -test), and per-line reasons!
"${REAL_CP}" -f "${SANDBOX}/state/real_xray_arm64" /koolshare/merlinray/bin/xray
chmod 0755 /koolshare/merlinray/bin/xray
dbus set mr_enable="0"
dbus remove mr_sources
dbus remove mr_reselect_required
for _ak in mr_active_state mr_active_node mr_active_fp mr_active_name mr_active_host mr_active_rot_fp mr_prior_other_fps; do
	dbus remove "$_ak" 2>/dev/null || true
done
rm -f /koolshare/merlinray/nodes.tsv /koolshare/merlinray/xray.json /koolshare/merlinray/reselect_required /tmp/merlinray_active_gen.hw /tmp/.merlinray_leg_src_mig
printf '%s\n' "$VLESS_URI" | base64 -w 0 > "${SANDBOX}/state/b4_sub1.b64"
printf '%s\n' "$SS_URI" | base64 -w 0 > "${SANDBOX}/state/b4_sub2.b64"
dbus set mr_sub_url="file://${SANDBOX}/state/b4_sub1.b64"
dbus set mr_manual_uris="$(printf '%s' "$VMESS_URI" | base64 -w 0)"
/bin/sh /koolshare/scripts/mr_sub.sh sync >/dev/null
[ -n "$(dbus get mr_sources)" ]
[ "$(dbus get mr_node_count)" = "2" ]

cat > "${SANDBOX}/state/b4_mixed.txt" <<EOF_B4MIX
file://${SANDBOX}/state/b4_sub1.b64
file://${SANDBOX}/state/b4_sub2.b64
{"tag":"B4-Trojan-Valid","protocol":"trojan","settings":{"servers":[{"address":"198.51.100.77","port":443,"password":"trojan_secret_pass"}]},"streamSettings":{"network":"tcp","security":"tls","tlsSettings":{"serverName":"t.example.com","fingerprint":"chrome"}}}
{"outbounds":[{"tag":"B4-SS-Array","protocol":"shadowsocks","settings":{"servers":[{"address":"198.51.100.88","port":8388,"method":"aes-256-gcm","password":"ss_array_pass"}]}},{"tag":"direct","protocol":"freedom","settings":{}}]}
{"tag":"B4-Insecure-JSON","protocol":"trojan","settings":{"servers":[{"address":"198.51.100.99","port":443,"password":"bad"}]},"streamSettings":{"network":"tcp","security":"tls","tlsSettings":{"serverName":"bad.example.com","allowInsecure":true}}}
{"tag":"B4-NoProto","settings":{}}
{"tag":"B4-BadXrayTest","protocol":"vless","settings":{"vnext":[{"address":"198.51.100.66","port":443,"users":[{"id":"not-a-valid-uuid","encryption":"invalid_enc_mode"}]}]}}
{broken_json_line}
unrecognized_garbage_line
EOF_B4MIX
dbus set mr_sources="b64:$(base64 -w 0 < "${SANDBOX}/state/b4_mixed.txt")"
B4_LOG="$(/bin/sh /koolshare/scripts/mr_sub.sh sync 2>&1 || true)"
[ "$(dbus get mr_node_count)" = "4" ]
grep -q "B4-Trojan-Valid" /koolshare/merlinray/nodes.tsv
grep -q "B4-SS-Array" /koolshare/merlinray/nodes.tsv
! grep -q "B4-Insecure-JSON" /koolshare/merlinray/nodes.tsv
! grep -q "B4-BadXrayTest" /koolshare/merlinray/nodes.tsv
printf '%s\n' "$B4_LOG" | grep -q "缺少字符串类型的 protocol 字段"
printf '%s\n' "$B4_LOG" | grep -q "run -test"
printf '%s\n' "$B4_LOG" | grep -q "不是合法的 JSON"
printf '%s\n' "$B4_LOG" | grep -q "内容无法识别"
inject_sandbox_shims "/koolshare/merlinray/bin" "1"
echo "  -> [PASS] B4 Unified mr_sources: Legacy migration, multi-URL sequential fetch, JSON single/array scrub + real Xray run -test gate, and per-line log reasons verified."

# (33) B6 Real v1.0.13 self-upgrade via its own /koolshare/scripts/mr_update.sh (inode-safe positive test + e816ee7 in-place cp -f negative control)
CAND_VER="$(tr -d '\r\n ' < "${ROOT_DIR}/plugin/merlinray/version")"
B6_MIRROR="${SANDBOX}/state/b6_mirror"
mkdir -p "${B6_MIRROR}/v${CAND_VER}" "${B6_MIRROR}/latest"
"${REAL_CP}" -f "${ROOT_DIR}/dist/version.json" "${B6_MIRROR}/version.json"
"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt" "${B6_MIRROR}/v${CAND_VER}/sha256sum.txt"
"${REAL_CP}" -f "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" "${B6_MIRROR}/v${CAND_VER}/merlinray_hnd_v8.tar.gz"
"${REAL_CP}" -f "${ROOT_DIR}/dist/sha256sum.txt" "${B6_MIRROR}/latest/sha256sum.txt"
"${REAL_CP}" -f "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" "${B6_MIRROR}/latest/merlinray_hnd_v8.tar.gz"

# 33a. Positive: install real published v1.0.13, run its own /koolshare/scripts/mr_update.sh upgrade & RPC upgrade -> rc=0, empty stderr, version==CAND_VER, XU6J03M6 in panel log
dbus set mr_enable="0"
prepare_historical_pkg "v1.0.13"
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(tr -d '\r\n ' < /koolshare/merlinray/version)" = "1.0.13" ]
[ "$(wc -c < /koolshare/scripts/mr_update.sh | tr -d ' ')" = "3141" ]

b6_cli_rc=0
MERLINV2RAY_DL_BASE="file://${B6_MIRROR}" /bin/sh /koolshare/scripts/mr_update.sh upgrade >"${SANDBOX}/state/b6_pos_cli.out" 2>"${SANDBOX}/state/b6_pos_cli.err" || b6_cli_rc=$?
if [ "$b6_cli_rc" -ne 0 ] || [ -s "${SANDBOX}/state/b6_pos_cli.err" ]; then
	echo "[FAIL] B6 positive CLI upgrade failed: rc=${b6_cli_rc} stderr=$(cat "${SANDBOX}/state/b6_pos_cli.err")" >&2
	exit 1
fi
[ "$(tr -d '\r\n ' < /koolshare/merlinray/version)" = "${CAND_VER}" ]
grep -q "XU6J03M6" "${SANDBOX}/state/b6_pos_cli.out"

prepare_historical_pkg "v1.0.13"
/bin/sh /tmp/merlinray/install.sh >/dev/null
[ "$(tr -d '\r\n ' < /koolshare/merlinray/version)" = "1.0.13" ]
: > /tmp/upload/mr_log.txt
b6_rpc_rc=0
MERLINV2RAY_DL_BASE="file://${B6_MIRROR}" busybox ash /koolshare/scripts/mr_update.sh 33001 upgrade >"${SANDBOX}/state/b6_pos_rpc.out" 2>"${SANDBOX}/state/b6_pos_rpc.err" || b6_rpc_rc=$?
if [ "$b6_rpc_rc" -ne 0 ] || [ -s "${SANDBOX}/state/b6_pos_rpc.err" ]; then
	echo "[FAIL] B6 positive RPC upgrade failed: rc=${b6_rpc_rc} stderr=$(cat "${SANDBOX}/state/b6_pos_rpc.err")" >&2
	exit 1
fi
[ "$(tr -d '\r\n ' < /koolshare/merlinray/version)" = "${CAND_VER}" ]
grep -q "XU6J03M6" /tmp/upload/mr_log.txt

# 33b. Negative Control: replace install_file in candidate tarball with e816ee7's in-place `cp -f "$src" "$dst"` and prove real v1.0.13 mr_update.sh fails with rc=2 & Unterminated!
B6_CTRL_STAGE="${SANDBOX}/state/b6_ctrl_stage"
B6_CTRL_MIRROR="${SANDBOX}/state/b6_ctrl_mirror"
mkdir -p "${B6_CTRL_STAGE}" "${B6_CTRL_MIRROR}/v${CAND_VER}"
tar -xzf "${ROOT_DIR}/dist/merlinray_hnd_v8.tar.gz" -C "${B6_CTRL_STAGE}"
"$HOST_PY3" - "${B6_CTRL_STAGE}/merlinray/install.sh" <<'PY_B6_CTRL'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
txt = p.read_text("utf-8")
start = txt.index("install_file() {")
end = txt.index("\n}\n", start) + 3
e816_install_file = '''install_file() {
	src="$1"
	dst="$2"
	mode="$3"
	[ -s "$src" ] || rollback_and_fail "安装包缺失文件 ${src}"
	src_sha=$(calc_sha256_file "$src") || rollback_and_fail "读取源文件摘要失败 ${src}"
	cp -f "$src" "$dst" || rollback_and_fail "复制文件失败 ${dst}"
	chmod "$mode" "$dst" || rollback_and_fail "设置文件权限失败 ${dst}"
	dst_sha=$(calc_sha256_file "$dst") || rollback_and_fail "读取目标文件摘要失败 ${dst}"
	[ "$src_sha" = "$dst_sha" ] || rollback_and_fail "写入摘要校验不一致 ${dst}"
	if [ "$mode" = "0755" ] && [ ! -x "$dst" ]; then
		rollback_and_fail "可执行权限校验失败 ${dst}"
	fi
}
'''
p.write_text(txt[:start] + e816_install_file + txt[end:], encoding="utf-8")
PY_B6_CTRL
chmod 0755 "${B6_CTRL_STAGE}/merlinray/install.sh"
tar -czf "${B6_CTRL_MIRROR}/v${CAND_VER}/merlinray_hnd_v8.tar.gz" -C "${B6_CTRL_STAGE}" merlinray
( cd "${B6_CTRL_MIRROR}/v${CAND_VER}" && sha256sum merlinray_hnd_v8.tar.gz > sha256sum.txt )
"${REAL_CP}" -f "${ROOT_DIR}/dist/version.json" "${B6_CTRL_MIRROR}/version.json"

for b6_sh in "/bin/sh" "busybox ash"; do
	prepare_historical_pkg "v1.0.13"
	/bin/sh /tmp/merlinray/install.sh >/dev/null
	b6_neg_rc=0
	MERLINV2RAY_DL_BASE="file://${B6_CTRL_MIRROR}" ${b6_sh} /koolshare/scripts/mr_update.sh upgrade >"${SANDBOX}/state/b6_neg.out" 2>"${SANDBOX}/state/b6_neg.err" || b6_neg_rc=$?
	if [ "${b6_sh}" = "/bin/sh" ]; then
		if [ "$b6_neg_rc" -ne 2 ] || ! grep -q "Unterminated" "${SANDBOX}/state/b6_neg.err"; then
			echo "[FAIL] B6 negative control (${b6_sh}) expected rc=2 + Unterminated, got rc=${b6_neg_rc} stderr=$(cat "${SANDBOX}/state/b6_neg.err")" >&2
			exit 1
		fi
	else
		if [ "$b6_neg_rc" -ne 2 ] || ! grep -qi "unterminated" "${SANDBOX}/state/b6_neg.err"; then
			echo "[FAIL] B6 negative control (${b6_sh}) expected rc=2 + unterminated, got rc=${b6_neg_rc} stderr=$(cat "${SANDBOX}/state/b6_neg.err")" >&2
			exit 1
		fi
	fi
	{
		echo "=== B6 Negative Control (${b6_sh} /koolshare/scripts/mr_update.sh upgrade with e816ee7 cp -f install_file) ==="
		echo "exit_code=${b6_neg_rc}"
		echo "stderr:"
		cat "${SANDBOX}/state/b6_neg.err"
	} >> "${SANDBOX}/state/b6_negative_control_report.txt"
done

prepare_v102_pkg
/bin/sh /tmp/merlinray/install.sh >/dev/null
echo "  -> [PASS] Regression #33 (B2/B6 Inode-Safe Upgrade): Real v1.0.13 self-upgrade returned rc=0 with empty stderr & XU6J03M6 sentinel; e816ee7 cp -f control reproduced rc=2 Unterminated quoted string on both dash and busybox ash."

touch "${SANDBOX}/state/sim_probe_stop"
wait "$SIM_PID" 2>/dev/null || true
wait "$ADG_PID" 2>/dev/null || true
echo "  -> [PASS] Regression (Osaka ARM #2 + R1/R2/R3 + S6 BusyBox-only): --doctor & stop verified all 4 telemetry layers with zero Python."

# 12) Clean Uninstall + Foreign PID / shared binary preservation!
/bin/sh /koolshare/scripts/uninstall_merlinray.sh >/dev/null
[ ! -d /koolshare/merlinray ]
[ ! -s "${SANDBOX}/state/iptables.chains" ]
[ ! -s "${SANDBOX}/state/ipsets" ]
[ ! -s "${SANDBOX}/state/cron" ]
! grep -q "MERLINRAY_HOOK" /jffs/scripts/wan-start 2>/dev/null
[ -z "$(dbus list mr_)" ]
[ -z "$(dbus get softcenter_module_merlinray_install)" ]
kill -0 "$FOREIGN_PID"
kill "$FOREIGN_PID" >/dev/null 2>&1 || true
[ "$(sha256sum /koolshare/bin/xray | awk '{print $1}')" = "$ORIG_FOREIGN_XRAY_SHA" ]
[ "$(sha256sum /koolshare/bin/chinadns-ng | awk '{print $1}')" = "$ORIG_FOREIGN_CDNS_SHA" ]
if [ -f "${SANDBOX}/state/python_poison_triggered" ]; then
	echo "[FAIL] S6 violation: a router script attempted to invoke python/python3!" >&2
	exit 1
fi
echo "  -> [PASS] Clean Uninstall left zero residue while foreign PID ${FOREIGN_PID} and /koolshare/bin binaries stayed intact (0 Python calls)."
EOS
chmod 0755 "${ROOTFS}/tmp/gate4_inner.sh"
chroot "${ROOTFS}" /bin/bash /tmp/gate4_inner.sh </dev/null
if [ -n "${B6_CONTROL_LOG_OUT:-}" ] && [ -s "${SANDBOX}/work/state/b6_negative_control_report.txt" ]; then
	cp -f "${SANDBOX}/work/state/b6_negative_control_report.txt" "${B6_CONTROL_LOG_OUT}"
fi
rm -f "${ROOTFS}/tmp/gate4_inner.sh"
OUTER_EOS

# Verify P2-5: host / was never mutated
if [ "${HOST_HAD_KOOLSHARE}" = "0" ] && [ -e /koolshare ]; then
	echo "[FAIL] P2-5 violation: /koolshare was created on host root!" >&2
	exit 1
fi
if [ "${HOST_HAD_JFFS}" = "0" ] && [ -e /jffs ]; then
	echo "[FAIL] P2-5 violation: /jffs was created on host root!" >&2
	exit 1
fi
if [ "${HOST_HAD_SKIPD}" = "0" ] && [ -e /usr/bin/skipd ]; then
	echo "[FAIL] P2-5 violation: /usr/bin/skipd was created on host!" >&2
	exit 1
fi
if [ "$(stat -c '%Y' /usr/bin)" != "${HOST_USRBIN_MTIME}" ]; then
	echo "[FAIL] P2-5 violation: host /usr/bin mtime changed!" >&2
	exit 1
fi

sh "${ROOT_DIR}/tests/control_state.sh" >/dev/null
busybox ash "${ROOT_DIR}/tests/control_state.sh" >/dev/null
echo "[PASS] Gate 4: BusyBox ash syntax + tmpfs-chroot isolation (P2-5) + zero-Python parity (S6) + all 33 regressions passed."
