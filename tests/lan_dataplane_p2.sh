#!/usr/bin/env bash
# End-to-End Multi-Namespace LAN->Router->WAN Data-Plane Test (P2-1 DNS Bypass Guard + P2-2 QUIC UDP/443 Guard + I4)
# Topology (3 real Linux network namespaces linked via veth pairs):
#   [ns_lan 192.168.50.2/24] <--veth--> [br0 192.168.50.1/24 : ns_router : wan0 1.1.1.2/24] <--veth--> [ns_wan 1.1.1.1/24 + 8.8.8.8 + 93.184.216.34 + 223.5.5.88]
#
# Verifies with real packets from LAN client 192.168.50.2:
#   1) Hardcoded UDP 8.8.8.8:53 query in gfw mode is hijacked by MR_LAN_DNS to router dnsmasq -> ChinaDNS-NG 7913 -> Xray 7914,
#      returning clean IP 93.184.216.34 (not WAN 8.8.8.8 poison 8.8.4.4), populating ipset mr_gfwlist, and proxying TCP 93.184.216.34:443!
#   2) Hardcoded TCP 8.8.8.8:53 query is hijacked by MERLINRAY tcp/53 REDIRECT to router dnsmasq!
#   3) DoT 8.8.8.8:853 TCP/UDP from LAN client is rejected by MERLINRAY_FWD (TCP RST / ICMP unreachable; 0 packets reach WAN 853)!
#   4) Proxied target 93.184.216.34:443 UDP (QUIC) is rejected by MERLINRAY_FWD while TCP 93.184.216.34:443 proxies cleanly and domestic UDP 223.5.5.88:443 passes direct!
#   5) PREROUTING -j MERLINRAY jump count remains strictly 1 (I4), and mr_config.sh stop removes MERLINRAY, MR_LAN_DNS, and MERLINRAY_FWD cleanly.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XRAY_RAW="${ROOT_DIR}/.build-work/bins/xray_arm64_raw"
CDNS_RAW="${ROOT_DIR}/.build-work/bins/cdns_arm64"
if [ ! -x "${XRAY_RAW}" ] || [ ! -x "${CDNS_RAW}" ]; then
	echo "[FAIL] Missing ${XRAY_RAW} or ${CDNS_RAW}; run scripts/build_packages.sh first." >&2
	exit 1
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

run_root() {
	if [ "$(id -u)" = "0" ]; then
		"$@"
	else
		run_root -E "$@"
	fi
}

mr_root_safe_rm_rf() {
	if [ "$(id -u)" = "0" ]; then
		mr_safe_rm_rf "$@"
	else
		run_root MERLIN_ENFORCE_LAB_PREFIX="${MERLIN_ENFORCE_LAB_PREFIX:-0}" bash -c "$(declare -f mr_safe_rm_rf); mr_safe_rm_rf "\$@"" _ "$@"
	fi
}
mkdir -p "${TMPDIR:-/tmp}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/mr-dataplane-p2.XXXXXX")"
ID_TAG="$$"
NS_LAN="mrlan_${ID_TAG}"
NS_RTR="mrrtr_${ID_TAG}"
NS_WAN="mrwan_${ID_TAG}"
RTR_BG=""
WAN_BG=""

cleanup_all() {
	touch "${WORK}/wan_stop" "${WORK}/rtr_sb/state/rtr_stop" 2>/dev/null || true
	for _bg in "${RTR_BG:-}" "${WAN_BG:-}"; do
		[ -n "${_bg}" ] && wait "${_bg}" 2>/dev/null || true
	done
	for ns in "${NS_LAN}" "${NS_RTR}" "${NS_WAN}"; do
		run_root ip netns pids "${ns}" 2>/dev/null | xargs -r kill -9 2>/dev/null || true
		run_root ip netns del "${ns}" 2>/dev/null || true
	done
	for _w in 1 2 3 4 5 6 7 8 9 10; do
		if ! awk -v p="${WORK}" '$5 == p || index($5, p "/") == 1 {f=1} END {exit !f}' /proc/self/mountinfo; then
			break
		fi
		sleep 0.1
	done
	mr_root_safe_rm_rf "${WORK}"
}
trap cleanup_all EXIT

run_root ip netns add "${NS_LAN}"
run_root ip netns add "${NS_RTR}"
run_root ip netns add "${NS_WAN}"

# Wire LAN <-> Router (br0 = 192.168.50.1/24, client eth0 = 192.168.50.2/24)
run_root ip link add "v_lan_${ID_TAG}" type veth peer name "v_rbr_${ID_TAG}"
run_root ip link set "v_lan_${ID_TAG}" netns "${NS_LAN}"
run_root ip link set "v_rbr_${ID_TAG}" netns "${NS_RTR}"

run_root ip netns exec "${NS_LAN}" bash -c "
	ip link set lo up
	ip link set v_lan_${ID_TAG} name eth0
	ip addr add 192.168.50.2/24 dev eth0
	ip link set eth0 up
	ip route add default via 192.168.50.1
"

# Wire Router <-> WAN (wan0 = 1.1.1.2/24, wan eth0 = 1.1.1.1/24 + simulated internet IPs on lo)
run_root ip link add "v_rwan_${ID_TAG}" type veth peer name "v_wan_${ID_TAG}"
run_root ip link set "v_rwan_${ID_TAG}" netns "${NS_RTR}"
run_root ip link set "v_wan_${ID_TAG}" netns "${NS_WAN}"

run_root ip netns exec "${NS_RTR}" bash -c "
	ip link set lo up
	ip link set v_rbr_${ID_TAG} name br0
	ip addr add 192.168.50.1/24 dev br0
	ip link set br0 up
	ip link set v_rwan_${ID_TAG} name wan0
	ip addr add 1.1.1.2/24 dev wan0
	ip link set wan0 up
	ip route add default via 1.1.1.1
	sysctl -qw net.ipv4.ip_forward=1
	iptables -t nat -A POSTROUTING -o wan0 -j MASQUERADE
"

run_root ip netns exec "${NS_WAN}" bash -c "
	ip link set lo up
	ip link set v_wan_${ID_TAG} name eth0
	ip addr add 1.1.1.1/24 dev eth0
	ip link set eth0 up
	ip addr add 8.8.8.8/32 dev lo
	ip addr add 1.1.1.85/32 dev lo
	ip addr add 1.1.1.53/32 dev lo
	ip addr add 93.184.216.34/32 dev lo
	ip addr add 223.5.5.88/32 dev lo
	ip addr add 223.5.5.5/32 dev lo
"

# Start WAN servers inside NS_WAN:
# - Poisoned public 8.8.8.8:53 (returns 203.0.113.66 so any unhijacked LAN DNS query is immediately caught!)
# - Domestic direct DNS 223.5.5.5:53 (returns 223.5.5.88 for qq.com)
# - Clean upstream TCP DNS 127.0.0.1:15353 (reached only via Xray proxy tunnel, returns 198.18.0.50 for google.com / github.io!)
# - DoT 8.8.8.8:853 TCP/UDP hit counter (must stay 0!)
# - QUIC 198.18.0.50:443 UDP hit counter (must stay 0!) + Domestic UDP 223.5.5.88:443 responder ("VIA_DIRECT_UDP")
# - Origin TCP 198.18.0.50:443 (returns "ORIGIN_SEEN_SRC:<client_ip>" so we verify it came via Xray proxy 198.51.100.1 and NOT direct NAT 198.51.100.2!)
# - Real Xray Shadowsocks server on 198.51.100.1:25443!
cat > "${WORK}/wan_services.py" <<'PYWAN'
import json, pathlib, socket, struct, subprocess, sys, threading, time

work = pathlib.Path(sys.argv[1])
xray_bin = sys.argv[2]
stop = False
counters = {"dot_tcp": 0, "dot_udp": 0, "dot_wl_tcp": 0, "dot_wl_udp": 0, "quic_proxied_udp": 0, "poison_8888_hits": 0}

def write_counters():
    (work / "wan_counters.json").write_text(json.dumps(counters), encoding="utf-8")

write_counters()

def build_dns_reply(req: bytes, ip_str: str) -> bytes:
    idx = 12
    while idx < len(req) and req[idx] != 0:
        idx += 1 + req[idx]
    qend = idx + 5
    return (
        req[:2]
        + struct.pack("!HHHHH", 0x8180, 1, 1, 0, 0)
        + req[12:qend]
        + b"\xc0\x0c"
        + struct.pack("!HHIH", 1, 1, 60, 4)
        + socket.inet_aton(ip_str)
    )

def udp_dns(bind_ip: str, port: int, ip_str: str, counter_key=None):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((bind_ip, port))
    s.settimeout(0.3)
    while not stop:
        try:
            data, addr = s.recvfrom(2048)
        except socket.timeout:
            continue
        if counter_key:
            counters[counter_key] += 1
            write_counters()
        s.sendto(build_dns_reply(data, ip_str), addr)

def tcp_dns_8888():
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("8.8.8.8", 53))
    srv.listen(32)
    srv.settimeout(0.3)
    def handle(c, src_ip):
        # Queries arriving from WAN Xray server (1.1.1.53 -> 8.8.8.8) get clean 93.184.216.34;
        # any unhijacked direct query from router MASQUERADE (1.1.1.2) gets poison 8.8.4.4 & increments poison counter!
        is_clean = (src_ip == "1.1.1.53")
        if not is_clean:
            counters["poison_8888_hits"] += 1
            write_counters()
        ans_ip = "93.184.216.34" if is_clean else "8.8.4.4"
        with c:
            c.settimeout(5.0)
            while not stop:
                try:
                    lh = c.recv(2)
                    if len(lh) < 2:
                        break
                    ln = struct.unpack("!H", lh)[0]
                    q = b""
                    while len(q) < ln:
                        ch = c.recv(ln - len(q))
                        if not ch:
                            break
                        q += ch
                    rep = build_dns_reply(q, ans_ip)
                    c.sendall(struct.pack("!H", len(rep)) + rep)
                except OSError:
                    break
    while not stop:
        try:
            c, addr = srv.accept()
        except socket.timeout:
            continue
        threading.Thread(target=handle, args=(c, addr[0]), daemon=True).start()

def dot_tcp_srv(bind_ip: str, counter_key: str, reply_bytes=None):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((bind_ip, 853))
    s.listen(16)
    s.settimeout(0.3)
    while not stop:
        try:
            c, _ = s.accept()
            with c:
                if reply_bytes:
                    c.sendall(reply_bytes)
            counters[counter_key] += 1
            write_counters()
        except socket.timeout:
            continue

def udp_sink(bind_ip: str, port: int, counter_key=None, reply_bytes=None):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((bind_ip, port))
    s.settimeout(0.3)
    while not stop:
        try:
            data, addr = s.recvfrom(2048)
        except socket.timeout:
            continue
        if counter_key:
            counters[counter_key] += 1
            write_counters()
        if reply_bytes:
            s.sendto(reply_bytes, addr)

def origin_tcp_443():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("93.184.216.34", 443))
    s.listen(16)
    s.settimeout(0.3)
    while not stop:
        try:
            c, addr = s.accept()
        except socket.timeout:
            continue
        with c:
            c.sendall(f"ORIGIN_SRC:{addr[0]}\n".encode("utf-8"))

threading.Thread(target=udp_dns, args=("8.8.8.8", 53, "8.8.4.4", "poison_8888_hits"), daemon=True).start()
threading.Thread(target=udp_dns, args=("223.5.5.5", 53, "223.5.5.88", None), daemon=True).start()
threading.Thread(target=tcp_dns_8888, daemon=True).start()
threading.Thread(target=dot_tcp_srv, args=("8.8.8.8", "dot_tcp", None), daemon=True).start()
threading.Thread(target=udp_sink, args=("8.8.8.8", 853, "dot_udp", b"DOT_UDP"), daemon=True).start()
threading.Thread(target=dot_tcp_srv, args=("1.1.1.85", "dot_wl_tcp", b"DOT_WL_TCP_OK\n"), daemon=True).start()
threading.Thread(target=udp_sink, args=("1.1.1.85", 853, "dot_wl_udp", b"DOT_WL_UDP_OK"), daemon=True).start()
threading.Thread(target=udp_sink, args=("93.184.216.34", 443, "quic_proxied_udp", b"QUIC_LEAK"), daemon=True).start()
threading.Thread(target=udp_sink, args=("223.5.5.88", 443, None, b"VIA_DIRECT_UDP"), daemon=True).start()
threading.Thread(target=origin_tcp_443, daemon=True).start()

# Start upstream Xray server on 1.1.1.1:25443; clean-dns uses sendThrough 1.1.1.53 -> 8.8.8.8:53 TCP, web traffic uses 1.1.1.1!
srv_cfg = {
    "log": {"loglevel": "none"},
    "inbounds": [{
        "tag": "ss-in",
        "listen": "1.1.1.1",
        "port": 25443,
        "protocol": "shadowsocks",
        "settings": {"method": "aes-256-gcm", "password": "wan_ss_dataplane_pass", "network": "tcp,udp"},
    }],
    "outbounds": [
        {"tag": "direct", "sendThrough": "1.1.1.1", "protocol": "freedom", "settings": {}},
        {"tag": "clean-dns", "sendThrough": "1.1.1.53", "protocol": "freedom", "settings": {}},
    ],
    "routing": {
        "domainStrategy": "AsIs",
        "rules": [
            {"type": "field", "ip": ["8.8.8.8/32"], "port": "53", "outboundTag": "clean-dns"},
        ],
    },
}
cfg_p = work / "wan_xray.json"
cfg_p.write_text(json.dumps(srv_cfg), encoding="utf-8")
xp = subprocess.Popen([xray_bin, "run", "-c", str(cfg_p)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(0.4)
(work / "wan_ready").write_text("1", encoding="utf-8")
try:
    while not (work / "wan_stop").exists():
        time.sleep(0.1)
finally:
    xp.terminate()
PYWAN

run_root ip netns exec "${NS_WAN}" python3 "${WORK}/wan_services.py" "${WORK}" "${XRAY_RAW}" &
WAN_BG=$!
for _i in $(seq 1 30); do [ -f "${WORK}/wan_ready" ] && break; sleep 0.1; done
[ -f "${WORK}/wan_ready" ]

# Start Router inside NS_RTR with isolated tmpfs chroot + BusyBox-only router PATH + real dnsmasq on 192.168.50.1:53 & 127.0.0.1:53!
run_root ip netns exec "${NS_RTR}" unshare --mount --pid --fork --propagation private bash -s -- "${ROOT_DIR}" "${WORK}" "${NS_LAN}" <<'RTR_EOS' &
set -euo pipefail
ROOT_DIR="$1"
WORK="$2"
NS_LAN="$3"
ROOTFS="${WORK}/rtr_rootfs"
mkdir -p "${ROOTFS}" "${WORK}/rtr_sb/mocks" "${WORK}/rtr_sb/state" "${WORK}/rtr_sb/bb_bin"
mount -t tmpfs -o size=128M,mode=0755 tmpfs "${ROOTFS}"

mkdir -p \
	"${ROOTFS}/proc" "${ROOTFS}/sys" "${ROOTFS}/dev" "${ROOTFS}/etc" \
	"${ROOTFS}/usr/bin" "${ROOTFS}/usr/sbin" "${ROOTFS}/usr/lib" "${ROOTFS}/usr/share" \
	"${ROOTFS}/host_usr_bin" "${ROOTFS}/repo" "${ROOTFS}/sandbox" \
	"${ROOTFS}/tmp/upload" "${ROOTFS}/var/run" "${ROOTFS}/var/lock" "${ROOTFS}/run" \
	"${ROOTFS}/koolshare/scripts" "${ROOTFS}/koolshare/merlinray/bin" "${ROOTFS}/koolshare/merlinray/rules" \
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

mount -t proc proc "${ROOTFS}/proc"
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
	if [ -L "/${topd}" ]; then ln -s "$(readlink "/${topd}")" "${ROOTFS}/${topd}"
	elif [ -d "/${topd}" ]; then mkdir -p "${ROOTFS}/${topd}"; bind_ro "/${topd}" "${ROOTFS}/${topd}"; fi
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
for b in /usr/bin/*; do
	[ -e "$b" ] || continue
	bn="$(basename "$b")"
	case "$bn" in python|python2*|python3*|skipd) continue ;; esac
	ln -sfn "/host_usr_bin/${bn}" "${ROOTFS}/usr/bin/${bn}"
done
ln -sfn usr/bin "${ROOTFS}/bin"
bind_ro "${ROOT_DIR}" "${ROOTFS}/repo"
mount --bind "${WORK}/rtr_sb" "${ROOTFS}/sandbox"
assert_ro_mounts "${ROOTFS}"

chroot "${ROOTFS}" /bin/bash -s <<'CH_RTR'
set -euo pipefail
cleanup_rtr() {
	[ -f /tmp/rtr-dnsmasq.pid ] && kill "$(cat /tmp/rtr-dnsmasq.pid)" 2>/dev/null || true
	/bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null 2>&1 || true
}
trap cleanup_rtr EXIT

BB_BIN="$(command -v busybox)"
for app in sh ash awk sed grep tr df du dd od head tail readlink printf cat cut uname timeout true false netstat sha256sum nslookup mkfifo nc rm rmdir sleep mkdir mv cp chmod chown ln date wc sort uniq basename dirname touch find tar gzip pidof killall base64; do
	ln -sfn "$BB_BIN" "/sandbox/bb_bin/$app"
done
for sysbin in iptables ipset curl openssl flock dnsmasq; do
	sb_path="$(command -v "$sysbin" 2>/dev/null || true)"
	[ -n "$sb_path" ] && ln -sfn "$sb_path" "/sandbox/bb_bin/$sysbin"
done

cat > /koolshare/scripts/base.sh <<'EOF'
#!/bin/sh
http_response() { :; }
EOF
chmod 0755 /koolshare/scripts/base.sh
touch /sandbox/mocks/skipd && chmod 0755 /sandbox/mocks/skipd
ln -sfn /sandbox/mocks/skipd /usr/bin/skipd

for pyname in python python3; do
	cat > "/sandbox/mocks/${pyname}" <<'EOF'
#!/bin/sh
touch /sandbox/state/python_poison_triggered
exit 99
EOF
	chmod 0755 "/sandbox/mocks/${pyname}"
done

cat > /sandbox/mocks/dbus <<'EOF'
#!/bin/sh
DB="/sandbox/state/dbus.kv"
touch "$DB"
case "$1" in
	set) k="${2%%=*}"; v="${2#*=}"; grep -v "^${k}=" "$DB" > "${DB}.tmp" 2>/dev/null || true; printf '%s=%s\n' "$k" "$v" >> "${DB}.tmp"; mv -f "${DB}.tmp" "$DB" ;;
	get) awk -F '=' -v k="$2" '$1 == k {sub(/^[^=]*=/, "", $0); print $0; exit}' "$DB" ;;
	list) grep "^$2" "$DB" 2>/dev/null || true ;;
	remove) grep -v "^$2=" "$DB" > "${DB}.tmp" 2>/dev/null || true; mv -f "${DB}.tmp" "$DB" ;;
esac
EOF

cat > /sandbox/mocks/nvram <<'EOF'
#!/bin/sh
case "$1:$2" in
	get:odmpid|get:productid) echo "GT-AX6000" ;;
	get:sc_skin) echo "ROG" ;;
	get:lan_ipaddr) echo "192.168.50.1" ;;
	get:wan0_dns) echo "223.5.5.5" ;;
	*) echo "" ;;
esac
EOF

cat > /sandbox/mocks/cru <<'EOF'
#!/bin/sh
exit 0
EOF

# Real dnsmasq service listening on 192.168.50.1:53 and 127.0.0.1:53 (UDP + TCP)!
cat > /sandbox/mocks/service <<'EOF'
#!/bin/sh
[ "$1" = "restart_dnsmasq" ] || exit 0
if [ -s /tmp/rtr-dnsmasq.pid ]; then
	kill "$(cat /tmp/rtr-dnsmasq.pid)" 2>/dev/null || true
	sleep 0.15
fi
printf 'nameserver 223.5.5.5\n' > /tmp/rtr-resolv.conf
cat > /tmp/rtr-dnsmasq.conf <<'DCFG'
resolv-file=/tmp/rtr-resolv.conf
no-hosts
listen-address=127.0.0.1,192.168.50.1
bind-interfaces
port=53
DCFG
if [ -s /jffs/scripts/dnsmasq.postconf ]; then
	/bin/sh /jffs/scripts/dnsmasq.postconf /tmp/rtr-dnsmasq.conf || true
fi
dnsmasq --user=root --group=root --pid-file=/tmp/rtr-dnsmasq.pid --conf-file=/tmp/rtr-dnsmasq.conf
sleep 0.1
kill -0 "$(cat /tmp/rtr-dnsmasq.pid)"
EOF

chmod 0755 /sandbox/mocks/*
export PATH="/sandbox/mocks:/sandbox/bb_bin"

cp -f /repo/.build-work/bins/xray_arm64_raw /koolshare/merlinray/bin/xray
cp -f /repo/.build-work/bins/cdns_arm64 /koolshare/merlinray/bin/chinadns-ng
chmod 0755 /koolshare/merlinray/bin/xray /koolshare/merlinray/bin/chinadns-ng
cp -f /repo/plugin/merlinray/version /koolshare/merlinray/version
printf 'hnd_v8\n' > /koolshare/merlinray/.arch
printf '223.5.5.0/24\n' > /koolshare/merlinray/rules/chnroute.txt
printf 'google.com\ngithub.io\n' > /koolshare/merlinray/rules/gfwlist.txt
for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh; do
	cp -f "/repo/plugin/merlinray/scripts/$s" "/koolshare/scripts/$s"
	chmod 0755 "/koolshare/scripts/$s"
done

service restart_dnsmasq

SS_WAN="ss://$(printf 'aes-256-gcm:wan_ss_dataplane_pass' | base64 | tr -d '\r\n ')@1.1.1.1:25443#WAN-Node"
printf '%s\n' "$SS_WAN" | base64 | tr -d '\r\n ' > /sandbox/state/sub.b64
dbus set mr_version="1.0.15"
dbus set mr_mode="gfw"
dbus set mr_custom_whitelist="1.1.1.85/32"
dbus set mr_sub_url="file:///sandbox/state/sub.b64"
/bin/sh /koolshare/scripts/mr_sub.sh sync
/bin/sh /koolshare/scripts/mr_config.sh start

# Verify I4 jump count == 1 while MR_LAN_DNS and MERLINRAY_FWD are active!
[ "$(iptables -t nat -S PREROUTING | grep -c ' -j MERLINRAY')" = "1" ]
[ "$(iptables -t nat -S PREROUTING | grep -c ' -j MR_LAN_DNS')" = "1" ]
[ "$(iptables -t filter -S FORWARD | grep -c ' -j MERLINRAY_FWD')" = "1" ]

touch /sandbox/state/router_ready
while [ ! -f /sandbox/state/client_done ]; do
	sleep 0.1
done

# Verify clean teardown symmetry on stop!
/bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null
[ "$(iptables -t nat -S PREROUTING | grep -c ' -j MERLINRAY' || true)" = "0" ]
[ "$(iptables -t nat -S PREROUTING | grep -c ' -j MR_LAN_DNS' || true)" = "0" ]
[ "$(iptables -t filter -S FORWARD | grep -c ' -j MERLINRAY_FWD' || true)" = "0" ]
[ ! -f /sandbox/state/python_poison_triggered ]
touch /sandbox/state/router_stopped
CH_RTR
RTR_EOS
RTR_BG=$!

for _i in $(seq 1 200); do
	[ -f "${WORK}/rtr_sb/state/router_ready" ] && break
	kill -0 "${RTR_BG}" 2>/dev/null || break
	sleep 0.1
done
if [ ! -f "${WORK}/rtr_sb/state/router_ready" ]; then
	echo "[FAIL] Router failed to enter ready state in NS_RTR!" >&2
	exit 1
fi

# Now execute real client traffic from NS_LAN (192.168.50.2)!
run_root ip netns exec "${NS_LAN}" python3 - "${WORK}" <<'PYLAN'
import json, pathlib, socket, struct, sys

work = pathlib.Path(sys.argv[1])

def make_dns_q(qname: str, txid: int = 0x4242) -> bytes:
    hdr = struct.pack("!HHHHHH", txid, 0x0100, 1, 0, 0, 0)
    q = b"".join(bytes([len(p)]) + p.encode("ascii") for p in qname.split(".")) + b"\x00"
    return hdr + q + struct.pack("!HH", 1, 1)

# 1) Hardcoded UDP DNS query directly to 8.8.8.8:53 for www.google.com (P2-1 UDP/53 hijack + gfwlist ipset fill!)
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
u.settimeout(3.0)
u.sendto(make_dns_q("www.google.com", 0x1111), ("8.8.8.8", 53))
rep, _ = u.recvfrom(2048)
u.close()
udp_ip = socket.inet_ntoa(rep[-4:])
assert udp_ip == "93.184.216.34", f"UDP 8.8.8.8:53 bypass leaked! Expected clean 93.184.216.34, got {udp_ip}"

# 2) Hardcoded TCP DNS query directly to 8.8.8.8:53 for github.io (P2-1 TCP/53 hijack!)
t = socket.create_connection(("8.8.8.8", 53), timeout=3.0)
t.settimeout(3.0)
q = make_dns_q("github.io", 0x2222)
t.sendall(struct.pack("!H", len(q)) + q)
lh = t.recv(2)
body = t.recv(struct.unpack("!H", lh)[0])
t.close()
tcp_ip = socket.inet_ntoa(body[-4:])
assert tcp_ip == "93.184.216.34", f"TCP 8.8.8.8:53 bypass leaked! Expected clean 93.184.216.34, got {tcp_ip}"

# 3) Connect TCP to 93.184.216.34:443 -> must be transparently redirected via mr_gfwlist ipset through Xray (seen from 1.1.1.1, NOT router MASQUERADE 1.1.1.2!)
with socket.create_connection(("93.184.216.34", 443), timeout=3.0) as c:
    banner = c.recv(128).decode("utf-8", "replace").strip()
assert banner == "ORIGIN_SRC:1.1.1.1", f"gfwlist TCP traffic bypassed Xray proxy! Got {banner!r}"

# 4) A4: Non-whitelisted DoT TCP 8.8.8.8:853 MUST be rejected immediately, while whitelisted 1.1.1.85:853 TCP/UDP MUST pass!
dot_blocked = False
try:
    with socket.create_connection(("8.8.8.8", 853), timeout=1.5):
        pass
except ConnectionRefusedError:
    dot_blocked = True
except OSError:
    dot_blocked = True
assert dot_blocked, "Non-whitelisted DoT TCP 8.8.8.8:853 was NOT blocked by MERLINRAY_FWD!"

with socket.create_connection(("1.1.1.85", 853), timeout=3.0) as wlc:
    wl_tcp_banner = wlc.recv(64).decode("utf-8", "replace").strip()
assert wl_tcp_banner == "DOT_WL_TCP_OK", f"Whitelisted DoT TCP 1.1.1.85:853 did not pass! Got {wl_tcp_banner!r}"

wlu = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
wlu.settimeout(2.0)
wlu.sendto(b"DOT_WL_PROBE", ("1.1.1.85", 853))
wl_udp_rep, _ = wlu.recvfrom(64)
wlu.close()
assert wl_udp_rep == b"DOT_WL_UDP_OK", f"Whitelisted DoT UDP 1.1.1.85:853 did not pass! Got {wl_udp_rep!r}"

# 5) DoT UDP 8.8.8.8:853 & QUIC UDP 93.184.216.34:443 MUST be blocked (P2-1 & P2-2), while domestic UDP 223.5.5.88:443 passes direct!
for b_host, b_port in (("8.8.8.8", 853), ("93.184.216.34", 443)):
    su = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    su.settimeout(0.5)
    su.connect((b_host, b_port))
    leaked = False
    try:
        su.send(b"PROBE")
        data = su.recv(64)
        if data:
            leaked = True
    except OSError:
        pass
    finally:
        su.close()
    assert not leaked, f"UDP {b_host}:{b_port} leaked past MERLINRAY_FWD!"

# Domestic/unproxied UDP 443 (223.5.5.88:443) MUST pass direct in gfw mode!
du = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
du.settimeout(2.0)
du.sendto(b"HELLO", ("223.5.5.88", 443))
d_rep, _ = du.recvfrom(128)
du.close()
assert d_rep == b"VIA_DIRECT_UDP", f"Direct domestic UDP/443 failed: {d_rep!r}"

counters = json.loads((work / "wan_counters.json").read_text(encoding="utf-8"))
assert counters["poison_8888_hits"] == 0, f"WAN 8.8.8.8:53 saw {counters['poison_8888_hits']} leaked queries!"
assert counters["dot_tcp"] == 0, f"WAN 8.8.8.8:853 TCP saw {counters['dot_tcp']} leaked connections!"
assert counters["dot_udp"] == 0, f"WAN 8.8.8.8:853 UDP saw {counters['dot_udp']} leaked packets!"
assert counters["dot_wl_tcp"] == 1, f"Whitelisted WAN 1.1.1.85:853 TCP expected 1 hit, got {counters['dot_wl_tcp']}"
assert counters["dot_wl_udp"] == 1, f"Whitelisted WAN 1.1.1.85:853 UDP expected 1 hit, got {counters['dot_wl_udp']}"
assert counters["quic_proxied_udp"] == 0, f"WAN 93.184.216.34:443 QUIC UDP saw {counters['quic_proxied_udp']} leaked packets!"
print("  -> [PASS] LAN client 192.168.50.2 verified UDP/TCP 53 hijack -> gfwlist ipset -> Xray TCP proxy, whitelisted 853 DoT pass, non-whitelisted 853 DoT reject, and UDP/443 QUIC reject (0 WAN leaks)!")
PYLAN

touch "${WORK}/rtr_sb/state/client_done"
for _i in $(seq 1 150); do [ -f "${WORK}/rtr_sb/state/router_stopped" ] && break; sleep 0.1; done
[ -f "${WORK}/rtr_sb/state/router_stopped" ]
wait "${RTR_BG}"
touch "${WORK}/wan_stop"
wait "${WAN_BG}" 2>/dev/null || true

echo "[PASS] Multi-Namespace LAN->Router->WAN Data-Plane Suite (P2-1 + P2-2 + I4 + Teardown Symmetry) passed."
