#!/bin/sh
# MerlinV2Ray one-line SSH auto-detector, installer, subscription importer & rollback tool
# Usage on Asuswrt-Merlin / KoolCenter router SSH:
#   curl -4fsSL https://merlinv2ray.com/sh | sh
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --sub "https://..." --mode gfw
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1
#   curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor

set -e

DL_BASE="${MERLINV2RAY_DL_BASE:-https://merlinv2ray.com/dl}"
ACTION="install"
TARGET_VER="latest"
SUB_URL=""
NODE_URI=""
PROXY_MODE=""

log() {
	printf '[MerlinV2Ray] %s\n' "$*"
}

die() {
	printf '[MerlinV2Ray][ERROR] %s\n' "$*" >&2
	exit 1
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--install) ACTION="install"; shift ;;
		--rollback|--version)
			[ "$#" -ge 2 ] || die "缺少目标版本号参数（示例：--rollback 1.0.1）"
			ACTION="install"
			TARGET_VER="${2#v}"
			shift 2
			;;
		--sub)
			[ "$#" -ge 2 ] || die "缺少订阅地址参数"
			SUB_URL="$2"
			shift 2
			;;
		--uri)
			[ "$#" -ge 2 ] || die "缺少节点链接参数"
			NODE_URI="$2"
			shift 2
			;;
		--mode)
			[ "$#" -ge 2 ] || die "缺少分流模式参数（gfw | chn | global）"
			PROXY_MODE="$2"
			shift 2
			;;
		--doctor|--status) ACTION="doctor"; shift ;;
		--uninstall) ACTION="uninstall"; shift ;;
		*) die "未知参数：$1" ;;
	esac
done

detect_router_platform() {
	[ -d /koolshare ] && [ -x /usr/bin/skipd ] || die "当前路由器未检测到 KoolCenter / KoolShare 软件中心环境（缺少 /koolshare 或 /usr/bin/skipd）。"

	ODMPID=$(nvram get odmpid 2>/dev/null || true)
	PRODUCTID=$(nvram get productid 2>/dev/null || true)
	MODEL="${ODMPID:-$PRODUCTID}"
	UNAME_M=$(uname -m 2>/dev/null || true)
	KVER=$(uname -r 2>/dev/null | awk -F '.' '{print $1"."$2}')
	SC_PLAT=""
	if [ -x /koolshare/bin/sc-endpoint ]; then
		SC_PLAT=$(/koolshare/bin/sc-endpoint platform 2>/dev/null || true)
	fi

	case "$SC_PLAT" in
		mtksoft)   PLAT="mtk"; return 0 ;;
		qcasoft)   PLAT="qca"; return 0 ;;
		ipq32soft) PLAT="ipq32"; return 0 ;;
		ipq64soft) PLAT="ipq64"; return 0 ;;
	esac

	case "${KVER}:${UNAME_M}" in
		2.6:armv7l) PLAT="arm" ;;
		4.1:aarch64|4.19:aarch64) PLAT="hnd_v8" ;;
		4.1:armv7l|4.19:armv7l)   PLAT="hnd" ;;
		4.4:armv7l)               PLAT="qca" ;;
		5.4:armv7l)               PLAT="ipq32" ;;
		5.4:aarch64)
			case "$MODEL" in
				*BE6500*|*6500*|IPQ*|ipq*) PLAT="ipq64" ;;
				*) PLAT="mtk" ;;
			esac
			;;
		*)
			die "暂不支持当前架构与内核组合（MODEL=${MODEL}, ARCH=${UNAME_M}, KERNEL=${KVER}）。"
			;;
	esac
}

fetch_file() {
	url="$1"
	dest="$2"
	if command -v curl >/dev/null 2>&1; then
		curl -4fsSL --connect-timeout 10 --max-time 60 -o "$dest" "$url" && return 0
	fi
	if command -v wget >/dev/null 2>&1; then
		wget -q -T 45 -O "$dest" "$url" && return 0
	fi
	return 1
}

calc_sha256() {
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum "$1" | awk '{print $1}'
	elif command -v openssl >/dev/null 2>&1; then
		openssl dgst -sha256 "$1" | awk '{print $NF}'
	else
		die "路由器缺少 sha256sum 与 openssl，无法校验安装包完整性。"
	fi
}

is_elf_binary() {
	b="$1"
	[ -r "$b" ] || return 1
	if command -v od >/dev/null 2>&1; then
		m=$(dd if="$b" bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
		[ "$m" = "7f454c46" ] && return 0
		return 1
	fi
	head -c 4 "$b" 2>/dev/null | grep -q "ELF"
}

tcp_port_up() {
	port="$1"
	hex=$(printf '%04X' "$port" 2>/dev/null)
	for pf in /proc/net/tcp /proc/net/tcp6; do
		if [ -r "$pf" ]; then
			awk -v p=":${hex}" 'NR > 1 && toupper($2) ~ (p "$") && toupper($4) == "0A" {found=1; exit} END {exit(found ? 0 : 1)}' "$pf" 2>/dev/null && return 0
		fi
	done
	netstat -tln 2>/dev/null | grep -Eq "[:.]${port}[ \t]" && return 0
	return 1
}

udp_port_up() {
	port="$1"
	hex=$(printf '%04X' "$port" 2>/dev/null)
	for pf in /proc/net/udp /proc/net/udp6; do
		if [ -r "$pf" ]; then
			awk -v p=":${hex}" 'NR > 1 && toupper($2) ~ (p "$") {found=1; exit} END {exit(found ? 0 : 1)}' "$pf" 2>/dev/null && return 0
		fi
	done
	netstat -uln 2>/dev/null | grep -Eq "[:.]${port}[ \t]" && return 0
	return 1
}

v6only_inodes_sh() {
	ss_bin=$(command -v ss 2>/dev/null || true)
	[ -z "$ss_bin" ] && [ -x /usr/sbin/ss ] && ss_bin="/usr/sbin/ss"
	[ -z "$ss_bin" ] && [ -x /sbin/ss ] && ss_bin="/sbin/ss"
	[ -z "$ss_bin" ] && [ -x /bin/ss ] && ss_bin="/bin/ss"
	[ -z "$ss_bin" ] && [ -x /usr/bin/ss ] && ss_bin="/usr/bin/ss"
	[ -n "$ss_bin" ] || return 1
	ss_rc=0
	ss_out=$("$ss_bin" -ulne 2>/dev/null) || ss_rc=$?
	[ "$ss_rc" -eq 0 ] || return 1
	printf '%s\n' "$ss_out" | grep -q 'ino:[0-9]' || return 1
	printf '%s\n' "$ss_out" | awk '
	/ino:[0-9]+/ && /v6only:1/ {
		for (i = 1; i <= NF; i++) {
			if ($i ~ /^ino:[0-9]+$/) {
				sub(/^ino:/, "", $i)
				printf "%s ", $i
			}
		}
	}'
	return 0
}

v6wild_covers_ipv4_sh() {
	vw_port="$1"
	vw_host="${2:-127.0.0.1}"
	vw_hex=$(printf '%04X' "$vw_port" 2>/dev/null || true)
	[ -n "$vw_hex" ] || { printf '0\n'; return 0; }
	if [ -r /proc/net/udp ]; then
		if awk -v p=":${vw_hex}" 'NR > 1 && toupper($2) == ("00000000" p) {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp 2>/dev/null; then
			printf '0\n'
			return 0
		fi
	fi
	if command -v python3 >/dev/null 2>&1; then
		vw_py=$(python3 - "$vw_port" "$vw_host" <<'PY' 2>/dev/null || echo "unknown"
import errno, socket, sys
port = int(sys.argv[1])
fb = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else "127.0.0.1"
used4 = set()
for fn, off in (("/proc/net/udp", 0), ("/proc/net/udp6", 24)):
    try:
        with open(fn, "r") as f:
            next(f, None)
            for ln in f:
                ps = ln.split()
                if len(ps) > 1 and ":" in ps[1]:
                    ah, ph = ps[1].split(":", 1)
                    ah = ah.upper()
                    if int(ph, 16) != port:
                        continue
                    if off == 0 and len(ah) == 8:
                        raw = bytes.fromhex(ah)
                        used4.add(socket.inet_ntoa(raw[::-1] if sys.byteorder == "little" else raw))
                    elif off == 24 and len(ah) == 32 and ah[:24] in ("0000000000000000FFFF0000", "00000000000000000000FFFF"):
                        raw = bytes.fromhex(ah[24:])
                        used4.add(socket.inet_ntoa(raw[::-1] if ah[:24].endswith("FFFF0000") else raw))
    except Exception:
        pass
if "0.0.0.0" in used4:
    print("0")
    sys.exit(0)
cands = []
for h in (fb, "127.0.0.1", "127.254.254.53"):
    if h and h != "0.0.0.0" and h not in used4 and h not in cands:
        cands.append(h)
for h in cands:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.bind((h, port))
        print("0")
        sys.exit(0)
    except OSError as e:
        if e.errno == errno.EADDRINUSE:
            print("1")
            sys.exit(0)
        if e.errno == errno.EADDRNOTAVAIL:
            continue
        break
    finally:
        s.close()
print("0" if used4 else "unknown")
PY
)
		vw_py=$(printf '%s' "$vw_py" | tr -d '\r\n ')
		if [ "$vw_py" = "0" ] || [ "$vw_py" = "1" ]; then
			printf '%s\n' "$vw_py"
			return 0
		fi
	fi
	if [ -r /proc/net/udp ]; then
		if awk -v h="$vw_host" -v p=":${vw_hex}" '
		BEGIN {
			n = split(h, o, ".")
			hle = (n == 4) ? sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0) : ""
			hbe = (n == 4) ? sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0) : ""
		}
		NR > 1 {
			u = toupper($2)
			if (hle != "" && (u == (hle p) || u == (hbe p))) { found=1; exit }
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp 2>/dev/null; then
			printf '0\n'
			return 0
		fi
	fi
	dns_probe_host_port "$vw_host" "$vw_port" "www.qq.com" || true
	if [ "${LAST_DNS_PROBE:-0}" = "1" ]; then
		printf '1\n'
	else
		printf '0\n'
	fi
}

udp_host_port_up() {
	uh_host="$1"
	uh_port="$2"
	hex=$(printf '%04X' "$uh_port" 2>/dev/null)
	if [ -r /proc/net/udp ]; then
		awk -v h="$uh_host" -v p=":${hex}" '
		BEGIN {
			n = split(h, o, ".")
			if (n == 4) {
				hle = sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0)
				hbe = sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0)
			} else { hle = ""; hbe = "" }
		}
		NR > 1 {
			u = toupper($2)
			if (u == ("00000000" p) || (hle != "" && (u == (hle p) || u == (hbe p)))) {
				found=1; exit
			}
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp 2>/dev/null && return 0
	fi
	if [ -r /proc/net/udp6 ]; then
		awk -v h="$uh_host" -v p=":${hex}" '
		BEGIN {
			n = split(h, o, ".")
			if (n == 4) {
				hle = sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0)
				hbe = sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0)
			} else { hle = ""; hbe = "" }
		}
		NR > 1 {
			u = toupper($2)
			if (hle != "" && (u == ("0000000000000000FFFF0000" hle p) || u == ("00000000000000000000FFFF" hbe p))) {
				found=1; exit
			}
		}
		END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null && return 0
		if awk -v p=":${hex}" 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6o_list=$(v6only_inodes_sh 2>/dev/null || true)
			if awk -v p=":${hex}" -v v6o=" ${v6o_list} " '
				NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {
					if (index(v6o, " " $10 " ") == 0) { found=1; exit }
				}
				END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null; then
				def_v6o="0"
				if [ -r /proc/sys/net/ipv6/bindv6only ]; then
					[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
				fi
				if [ "$def_v6o" != "1" ] && [ "$(v6wild_covers_ipv4_sh "$uh_port" "$uh_host" | tr -d '\r\n ')" = "1" ]; then
					return 0
				fi
			fi
		fi
	fi
	if [ ! -r /proc/net/udp ]; then
		netstat -uln 2>/dev/null | grep -Eq "(0\.0\.0\.0|${uh_host})[:.]${uh_port}[ \t]" && return 0
	fi
	return 1
}

fresh_nonce() {
	n_hex=""
	if [ -r /dev/urandom ] && command -v od >/dev/null 2>&1; then
		n_hex=$(dd if=/dev/urandom bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
	fi
	[ -n "$n_hex" ] || n_hex="$$$(date +%S 2>/dev/null || echo 0)"
	printf '%s\n' "$n_hex"
}

read_pidfile_alive() {
	pf="$1"
	expected="$2"
	[ -f "$pf" ] || return 1
	p=$(sed -n '1p' "$pf" 2>/dev/null | tr -d '\r\n ')
	case "$p" in ''|*[!0-9]*) return 1 ;; esac
	kill -0 "$p" 2>/dev/null || return 1
	if [ -r "/proc/$p/stat" ]; then
		st=$(sed 's/^.*)//' "/proc/$p/stat" 2>/dev/null | awk '{print $1}')
		[ "$st" = "Z" ] && return 1
	fi
	if [ -n "$expected" ] && [ -r "/proc/$p/cmdline" ]; then
		cmd=$(tr '\000' ' ' <"/proc/$p/cmdline" 2>/dev/null || true)
		if [ -n "$cmd" ]; then
			case "$cmd" in
				*"$expected"*|*"/merlinray/bin/"*) ;;
				*) return 1 ;;
			esac
		fi
	fi
	printf '%s\n' "$p"
}

run_short_timeout() {
	if command -v timeout >/dev/null 2>&1 && timeout 1 true >/dev/null 2>&1; then
		timeout 3 "$@"
		return $?
	fi
	"$@"
}

parse_nslookup_answer() {
	pna_out="$1"
	pna_host="$2"
	pna_port="$3"
	pna_rc="$4"
	if printf '%s\n' "$pna_out" | grep -Eqi '(invalid option|unrecognized option|unknown option|illegal option|^usage:)'; then
		printf 'unverified\n'
		return 0
	fi
	printf '%s\n' "$pna_out" | awk -v h="$pna_host" -v p="$pna_port" -v rc="$pna_rc" '
	BEGIN { saw_srv=0; port_ok=(p == "53" ? 1 : 0); in_ans=0; saw_ip=0 }
	/^Server:[ \t]*/ { saw_srv=1 }
	!in_ans && (index($0, h ":" p) > 0 || index($0, h "#" p) > 0) { port_ok=1 }
	/^Name:[ \t]*/ { in_ans=1; next }
	in_ans && /^Address([ \t]+[0-9]+)?[ \t]*:[ \t]*/ {
		line = $0
		sub(/^Address([ \t]+[0-9]+)?[ \t]*:[ \t]*/, "", line)
		sub(/[ \t\r\n].*$/, "", line)
		if (line ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && line != "0.0.0.0") {
			n = split(line, oct, ".")
			if (n == 4 && oct[1]+0 <= 255 && oct[2]+0 <= 255 && oct[3]+0 <= 255 && oct[4]+0 <= 255) {
				saw_ip=1
			}
		} else if (line ~ /^[0-9a-fA-F:]+$/ && index(line, ":") > 0 && line != "::" && line != h ":" p) {
			saw_ip=1
		}
	}
	END {
		if (rc + 0 != 0) print "0"
		else if (!saw_srv || !port_ok) print "unverified"
		else if (saw_ip) print "1"
		else print "0"
	}'
}

dns_probe_host_port() {
	dp_host="$1"
	dp_port="$2"
	dp_qname="$3"
	LAST_DNS_PROBE="unverified"
	if command -v dig >/dev/null 2>&1; then
		dp_ans=$(run_short_timeout dig +time=2 +tries=1 +short -p "$dp_port" "@${dp_host}" "$dp_qname" A 2>/dev/null || true)
		if printf '%s\n' "$dp_ans" | awk '
			/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $0 != "0.0.0.0" { ok=1 }
			/^[0-9a-fA-F:]+$/ && index($0, ":") > 0 && $0 != "::" { ok=1 }
			END { exit(ok ? 0 : 1) }'; then
			LAST_DNS_PROBE="1"
		else
			LAST_DNS_PROBE="0"
		fi
		return 0
	fi
	if command -v nslookup >/dev/null 2>&1; then
		dp_rc=0
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			if nslookup --help 2>&1 | grep -Fq -- '-type='; then
				dp_out=$(run_short_timeout nslookup -type=a "$dp_qname" "${dp_host}:${dp_port}" 2>&1) || dp_rc=$?
			else
				dp_out=$(run_short_timeout nslookup "$dp_qname" "${dp_host}:${dp_port}" 2>&1) || dp_rc=$?
			fi
		else
			dp_out=$(run_short_timeout nslookup "-port=${dp_port}" -timeout=2 -retry=1 "$dp_qname" "$dp_host" 2>&1) || dp_rc=$?
		fi
		LAST_DNS_PROBE=$(parse_nslookup_answer "$dp_out" "$dp_host" "$dp_port" "$dp_rc" | tr -d '\r\n ')
		[ -z "$LAST_DNS_PROBE" ] && LAST_DNS_PROBE="unverified"
		return 0
	fi
	LAST_DNS_PROBE="unverified"
	return 0
}

list_udp_port_owners_sh() {
	lupo_port="$1"
	lupo_hex=$(printf '%04X' "$lupo_port" 2>/dev/null || true)
	[ -n "$lupo_hex" ] || return 0
	lupo_rows=""
	if [ -r /proc/net/udp ]; then
		lr4=$(awk -v p=":${lupo_hex}" '
		function h2d(s,   i, c, v, d) {
			v = 0
			for (i = 1; i <= length(s); i++) {
				c = toupper(substr(s, i, 1))
				d = index("0123456789ABCDEF", c) - 1
				if (d < 0) return 0
				v = v * 16 + d
			}
			return v
		}
		NR > 1 && toupper($2) ~ (p "$") && $10 != "0" {
			a = substr($2, 1, 8)
			ip = h2d(substr(a,7,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,1,2))
			print "inet4|" ip "|" $10
		}' /proc/net/udp 2>/dev/null || true)
		[ -n "$lr4" ] && lupo_rows="${lupo_rows} ${lr4}"
	fi
	if [ -r /proc/net/udp6 ]; then
		v6o_list=$(v6only_inodes_sh 2>/dev/null || true)
		def_v6o="0"
		v6w_dual="0"
		if [ -r /proc/sys/net/ipv6/bindv6only ]; then
			[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
		fi
		if [ "$def_v6o" != "1" ] && awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" && index(v6o, " " $10 " ") == 0 {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6w_dual=$(v6wild_covers_ipv4_sh "$lupo_port" "127.0.0.1" | tr -d '\r\n ')
		fi
		lr6=$(awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " -v def_v6o="$def_v6o" -v v6w_dual="$v6w_dual" '
		function h2d(s,   i, c, v, d) {
			v = 0
			for (i = 1; i <= length(s); i++) {
				c = toupper(substr(s, i, 1))
				d = index("0123456789ABCDEF", c) - 1
				if (d < 0) return 0
				v = v * 16 + d
			}
			return v
		}
		NR > 1 && toupper($2) ~ (p "$") && $10 != "0" {
			u = toupper(substr($2, 1, 32))
			ino = $10
			if (u == "00000000000000000000000000000000") {
				if (index(v6o, " " ino " ") > 0 || def_v6o == "1" || v6w_dual != "1") {
					print "inet6_only|::|" ino
				} else {
					print "inet6_dual|::|" ino
				}
			} else if (u == "00000000000000000000000001000000" || u == "00000000000000000000000000000001") {
				print "inet6_only|::1|" ino
			} else if (substr(u, 1, 24) == "0000000000000000FFFF0000") {
				a = substr(u, 25, 8)
				ip = h2d(substr(a,7,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,1,2))
				print "inet6_mapped|" ip "|" ino
			} else if (substr(u, 1, 24) == "00000000000000000000FFFF") {
				a = substr(u, 25, 8)
				ip = h2d(substr(a,1,2)) "." h2d(substr(a,3,2)) "." h2d(substr(a,5,2)) "." h2d(substr(a,7,2))
				print "inet6_mapped|" ip "|" ino
			} else {
				print "inet6_only|v6|" ino
			}
		}' /proc/net/udp6 2>/dev/null || true)
		[ -n "$lr6" ] && lupo_rows="${lupo_rows} ${lr6}"
	fi
	[ -n "$lupo_rows" ] || return 0
	for srow in $lupo_rows; do
		sfam=${srow%%|*}
		srest=${srow#*|}
		sip=${srest%%|*}
		sino=${srest#*|}
		for fd in /proc/[0-9]*/fd/*; do
			[ -L "$fd" ] || continue
			if [ "$(readlink "$fd" 2>/dev/null || true)" = "socket:[${sino}]" ]; then
				opdir=${fd%/fd/*}
				opid=${opdir#/proc/}
				ocomm=$(tr -d '\r\n ' <"$opdir/comm" 2>/dev/null || true)
				ost=$(sed 's/^.*)//' "$opdir/stat" 2>/dev/null | awk '{if ($1 != "Z") print $20}')
				[ -n "$ocomm" ] && [ -n "$ost" ] || break
				ocmd=$(tr '\000' ' ' <"$opdir/cmdline" 2>/dev/null || true)
				side_dns="0"
				if [ "$ocomm" = "dnsmasq" ]; then
					case "$ocmd" in
						*"/state/dnsmasq"*|*"--conf-file=/dev/null"*) side_dns="1" ;;
					esac
				fi
				printf '%s|%s|%s|%s|%s|%s\n' "$sfam" "$sip" "$opid" "$ocomm" "$ost" "$side_dns"
				break
			fi
		done
	done
}

endpoint_owner_for_host_sh() {
	eof_host="$1"
	eof_rows="$2"
	printf '%s\n' "$eof_rows" | awk -F '|' -v h="$eof_host" '
	NF >= 6 {
		fam = $1; addr = $2
		if (fam == "inet4" && addr == h) { if (p1 == "") p1 = $0 }
		else if (fam == "inet6_mapped" && addr == h) { if (p2 == "") p2 = $0 }
		else if (fam == "inet4" && addr == "0.0.0.0") { if (p3 == "") p3 = $0 }
		else if (fam == "inet6_dual" && addr == "::") { if (p4 == "") p4 = $0 }
	}
	END {
		if (p1 != "") print p1
		else if (p2 != "") print p2
		else if (p3 != "") print p3
		else if (p4 != "") print p4
	}'
}

detect_dns_frontend() {
	FRONT_HOST="127.0.0.1"
	FRONT_HOSTS="127.0.0.1"
	MANAGED_FRONT_HOSTS=""
	CUSTOM_FRONT_HOSTS=""
	FRONT_PORT=""
	FRONT_CUSTOM="0"
	FRONT_OWNER="firmware"

	found_hosts=""
	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! is_elf_binary "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shosts=$(awk '{
			line = $0
			while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
				print substr(line, RSTART + 17, RLENGTH - 17)
				line = substr(line, RSTART + RLENGTH)
			}
		}' "$svc_bin" 2>/dev/null || true)
		[ -n "$sp" ] && FRONT_PORT="$sp"
		[ -n "$shosts" ] && found_hosts="$shosts"
	fi

	extra_cfgs=""
	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/comm" ] || continue
		[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
		pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
		case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
		if [ -z "$FRONT_PORT" ]; then
			pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
			[ -n "$pp" ] && FRONT_PORT="$pp"
		fi
		cfp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--conf-file=\([^ ]*\).*/\1/p' | tail -n 1)
		if [ -n "$cfp" ] && [ "$cfp" != "/dev/null" ] && [ -r "$cfp" ]; then
			extra_cfgs="${extra_cfgs} ${cfp}"
		fi
	done

	cfg_port=""
	cfg_hosts=""
	for dcf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf /jffs/configs/dnsmasq.conf.add $extra_cfgs; do
		[ -r "$dcf" ] || continue
		cp_val=$(sed -n 's/^[ \t]*port[ \t]*=[ \t]*\([0-9][0-9]*\).*/\1/p' "$dcf" 2>/dev/null | tail -n 1)
		[ -n "$cp_val" ] && cfg_port="$cp_val"
		ch_val=$(awk '{
			sub(/#.*$/, "")
			if ($0 ~ /^[ \t]*listen-address[ \t]*=/) {
				sub(/^[ \t]*listen-address[ \t]*=[ \t]*/, "")
				sub(/[ \t\r\n]+$/, "")
				n = split($0, a, ",")
				for (i = 1; i <= n; i++) {
					gsub(/[ \t]/, "", a[i])
					if (a[i] ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && a[i] != "127.0.0.53" && a[i] != "127.0.0.54") print a[i]
				}
			}
		}' "$dcf" 2>/dev/null || true)
		[ -n "$ch_val" ] && cfg_hosts="${cfg_hosts} ${ch_val}"
	done

	if [ -z "$FRONT_PORT" ]; then
		if [ "$cfg_port" = "0" ]; then
			FRONT_PORT="0"
			FRONT_CUSTOM="1"
		elif [ -n "$cfg_port" ]; then
			FRONT_PORT="$cfg_port"
		else
			FRONT_PORT="53"
		fi
	fi
	[ -z "$found_hosts" ] && [ -n "$cfg_hosts" ] && found_hosts="$cfg_hosts"
	if [ -z "$found_hosts" ]; then
		for pdir in /proc/[0-9]*; do
			[ -r "$pdir/comm" ] || continue
			[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
			pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
			case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
			ch_cmd=$(printf '%s\n' "$pcmd" | awk '{
				line = $0
				while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
					ip = substr(line, RSTART + 17, RLENGTH - 17)
					if (ip != "127.0.0.53" && ip != "127.0.0.54") print ip
					line = substr(line, RSTART + RLENGTH)
				}
			}')
			[ -n "$ch_cmd" ] && found_hosts="${found_hosts} ${ch_cmd}"
		done
	fi

	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && FRONT_PORT="$MR_PROBE_FRONT_PORT"
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null | awk '{print $1}' || true)
	bound_dnsmasq_hosts=""
	wildcard_bound="0"
	owner_rows=""

	if [ "$FRONT_PORT" = "0" ]; then
		FRONT_CUSTOM="1"
	else
		owner_rows=$(list_udp_port_owners_sh "$FRONT_PORT" || true)
		if [ -n "$owner_rows" ]; then
			while IFS='|' read -r sfam sip _opid ocomm _ost side_dns; do
				[ -n "$sip" ] || continue
				if [ "$ocomm" = "dnsmasq" ] && [ "$side_dns" = "0" ]; then
					if { [ "$sfam" = "inet4" ] && [ "$sip" = "0.0.0.0" ]; } || { [ "$sfam" = "inet6_dual" ] && [ "$sip" = "::" ]; }; then
						wildcard_bound="1"
					elif { [ "$sfam" = "inet4" ] || [ "$sfam" = "inet6_mapped" ]; } && [ "$sip" != "127.0.0.53" ] && [ "$sip" != "127.0.0.54" ] && [ "$sip" != "223.5.5.5" ] && [ "$sip" != "119.29.29.29" ]; then
						bound_dnsmasq_hosts="${bound_dnsmasq_hosts} ${sip}"
					fi
				fi
			done <<EOF_SOWN
$owner_rows
EOF_SOWN
		fi
	fi

	if [ -n "${MR_PROBE_FRONT_HOST:-}" ]; then
		FRONT_HOST="$MR_PROBE_FRONT_HOST"
		FRONT_HOSTS="$MR_PROBE_FRONT_HOST"
	else
		cand_src=""
		if [ -n "$found_hosts" ]; then
			cand_src="$found_hosts"
		elif [ -n "$bound_dnsmasq_hosts" ] && [ "$wildcard_bound" != "1" ]; then
			cand_src="$bound_dnsmasq_hosts"
		elif [ -n "$lan_ip" ] && [ "$wildcard_bound" = "1" ]; then
			cand_src="$lan_ip 127.0.0.1"
		fi
		dedup_hosts=""
		primary_host=""
		for ch in $cand_src; do
			[ "$ch" = "0.0.0.0" ] && continue
			case " $dedup_hosts " in *" $ch "*) continue ;; esac
			dedup_hosts="${dedup_hosts:+$dedup_hosts }$ch"
			if [ -z "$primary_host" ] || { [ "$primary_host" = "127.0.0.1" ] && [ "$ch" != "127.0.0.1" ]; }; then
				primary_host="$ch"
			fi
		done
		if [ -n "$dedup_hosts" ]; then
			FRONT_HOSTS="$dedup_hosts"
			FRONT_HOST="${primary_host:-127.0.0.1}"
		else
			FRONT_HOST="127.0.0.1"
			FRONT_HOSTS="127.0.0.1"
		fi
	fi

	if [ "$FRONT_PORT" != "0" ]; then
		for fh in $FRONT_HOSTS; do
			mrow=$(endpoint_owner_for_host_sh "$fh" "$owner_rows")
			if [ -z "$mrow" ]; then
				MANAGED_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:+$MANAGED_FRONT_HOSTS }$fh"
			else
				m_comm=$(printf '%s' "$mrow" | cut -d '|' -f 4)
				if [ "$m_comm" = "dnsmasq" ]; then
					MANAGED_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:+$MANAGED_FRONT_HOSTS }$fh"
				else
					CUSTOM_FRONT_HOSTS="${CUSTOM_FRONT_HOSTS:+$CUSTOM_FRONT_HOSTS }$fh"
				fi
			fi
		done
		if [ -z "$MANAGED_FRONT_HOSTS" ] && [ -n "$CUSTOM_FRONT_HOSTS" ]; then
			FRONT_CUSTOM="1"
		else
			FRONT_CUSTOM="0"
			for mfh in $MANAGED_FRONT_HOSTS; do
				FRONT_HOST="$mfh"
				break
			done
		fi
	fi

	if [ "$FRONT_CUSTOM" = "1" ]; then
		FRONT_OWNER="custom"
	elif [ -s /jffs/configs/dnsmasq.d/merlinray.conf ] && { grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null || grep -q "conf-dir=/jffs/configs/dnsmasq.d" /etc/dnsmasq.conf 2>/dev/null; }; then
		FRONT_OWNER="plugin"
	else
		FRONT_OWNER="firmware"
	fi
}

run_doctor() {
	detect_router_platform
	JFFS_KB=$(df -k /jffs 2>/dev/null | awk 'NR==2 {print $4}')
	INST_VER=$(dbus get mr_version 2>/dev/null || true)
	ENABLE=$(dbus get mr_enable 2>/dev/null || echo "0")
	ROUTING_MODE=$(dbus get mr_mode 2>/dev/null | tr -d '\r\n ')
	[ -z "$ROUTING_MODE" ] && ROUTING_MODE="gfw"
	NODES=$(dbus get mr_node_count 2>/dev/null || echo "0")
	XRAY_BIN_OK="0"
	CDNS_BIN_OK="0"
	[ -x /koolshare/merlinray/bin/xray ] && XRAY_BIN_OK="1"
	[ -x /koolshare/merlinray/bin/chinadns-ng ] && CDNS_BIN_OK="1"

	XRAY_PID=$(read_pidfile_alive /var/run/merlinray_xray.pid /koolshare/merlinray/bin/xray || read_pidfile_alive /tmp/merlinray_xray.pid /koolshare/merlinray/bin/xray || true)
	CDNS_PID=$(read_pidfile_alive /var/run/merlinray_cdns.pid /koolshare/merlinray/bin/chinadns-ng || read_pidfile_alive /tmp/merlinray_cdns.pid /koolshare/merlinray/bin/chinadns-ng || true)

	DISK_CFG_HAS_7914="0"
	if [ -s /koolshare/merlinray/xray.json ] && \
	   grep -q '"dns-tunnel"' /koolshare/merlinray/xray.json 2>/dev/null && \
	   grep -Eq '"port"[ \t]*:[ \t]*7914([^0-9]|$)' /koolshare/merlinray/xray.json 2>/dev/null && \
	   grep -Eq '"outboundTag"[ \t]*:[ \t]*"proxy"' /koolshare/merlinray/xray.json 2>/dev/null && \
	   ! grep -Eqi '"(allowInsecure|insecure|skip-cert-verify|skipCertVerify|tlsAllowInsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")' /koolshare/merlinray/xray.json 2>/dev/null; then
		DISK_CFG_HAS_7914="1"
	fi

	CFG_OK="0"
	if [ "$XRAY_BIN_OK" = "1" ] && [ "$DISK_CFG_HAS_7914" = "1" ]; then
		if /koolshare/merlinray/bin/xray run -test -c /koolshare/merlinray/xray.json >/dev/null 2>&1; then
			CFG_OK="1"
		fi
	fi

	ROLLBACK_REASON=$(dbus get mr_rollback_reason 2>/dev/null | tr -d '\r\n ')
	LEGACY_LAYOUT="0"
	if [ "$XRAY_BIN_OK" != "1" ] && [ "$CDNS_BIN_OK" != "1" ] && [ -f /koolshare/scripts/mr_config.sh ]; then
		case "${INST_VER:-}" in
			1.0.0|1.0.1) LEGACY_LAYOUT="1" ;;
			*)
				case "$ROLLBACK_REASON" in legacy_*|*:1.0.0*|*:1.0.1*) LEGACY_LAYOUT="1" ;; esac
				;;
		esac
	fi

	LOADED_CFG_MATCH="0"
	if [ -s /koolshare/merlinray/xray.json ]; then
		DISK_SHA=$(calc_sha256 /koolshare/merlinray/xray.json 2>/dev/null || true)
		LOAD_SHA=$(dbus get mr_loaded_cfg_hash 2>/dev/null | tr -d '\r\n ')
		if [ -n "$DISK_SHA" ] && [ "$DISK_SHA" = "$LOAD_SHA" ]; then
			LOADED_CFG_MATCH="1"
		fi
	fi

	ACTIVE_NODE_MATCH="1"
	DOC_REQ_FLAG=$(dbus get mr_reselect_required 2>/dev/null | tr -d '\r\n ')
	if [ -s /koolshare/merlinray/xray.json ]; then
		if [ "$DOC_REQ_FLAG" = "1" ] || [ -f /koolshare/merlinray/reselect_required ]; then
			ACTIVE_NODE_MATCH="0"
		fi
		DOC_CFG_OB=$(sed -n 's/^[ \t]*\({"tag":"proxy".*}\)[ \t,]*$/\1/p' /koolshare/merlinray/xray.json 2>/dev/null | sed -n '1p')
		DOC_NORM_CFG=$(printf '%s' "$DOC_CFG_OB" | awk '{gsub(/,"useSystemCA":(true|false)/, ""); gsub(/"useSystemCA":(true|false),/, ""); printf "%s", $0}')
		DOC_ACT_ID=$(dbus get mr_active_node 2>/dev/null | tr -d '\r\n ')
		DOC_ACT_NAME=$(dbus get mr_active_name 2>/dev/null | tr -d '\r\n')
		DOC_ACT_HOST=$(dbus get mr_active_host 2>/dev/null | tr -d '\r\n ')
		DOC_ACT_FP=$(dbus get mr_active_fp 2>/dev/null | tr -d '\r\n ')
		if [ -s /koolshare/merlinray/nodes.tsv ]; then
			if [ -z "$DOC_ACT_ID" ]; then
				ACTIVE_NODE_MATCH="0"
			else
				DOC_ROW=$(awk -F '\t' -v id="$DOC_ACT_ID" '$1 == id {print; found=1; exit} END {if (!found) exit 1}' /koolshare/merlinray/nodes.tsv 2>/dev/null || true)
				if [ -z "$DOC_ROW" ]; then
					ACTIVE_NODE_MATCH="0"
				else
					DOC_ROW_NAME=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $3}')
					DOC_ROW_HOST=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $4}')
					DOC_ROW_OB=$(printf '%s\n' "$DOC_ROW" | awk -F '\t' '{print $6}')
					DOC_NORM_ROW=$(printf '%s' "$DOC_ROW_OB" | awk '{gsub(/,"useSystemCA":(true|false)/, ""); gsub(/"useSystemCA":(true|false),/, ""); printf "%s", $0}')
					if [ -n "$DOC_NORM_CFG" ] && [ "$DOC_NORM_CFG" != "$DOC_NORM_ROW" ]; then
						ACTIVE_NODE_MATCH="0"
					elif [ -n "$DOC_ACT_NAME" ] && [ "$DOC_ACT_NAME" != "$DOC_ROW_NAME" ]; then
						ACTIVE_NODE_MATCH="0"
					elif [ -n "$DOC_ACT_HOST" ] && [ "$DOC_ACT_HOST" != "$DOC_ROW_HOST" ]; then
						ACTIVE_NODE_MATCH="0"
					elif [ -n "$DOC_ACT_FP" ] && [ -n "$DOC_NORM_ROW" ] && command -v sha256sum >/dev/null 2>&1; then
						DOC_ROW_FP=$(printf '%s' "$DOC_NORM_ROW" | sha256sum 2>/dev/null | awk '{print $1}')
						[ -n "$DOC_ROW_FP" ] && [ "$DOC_ACT_FP" != "$DOC_ROW_FP" ] && ACTIVE_NODE_MATCH="0"
					fi
				fi
			fi
		elif [ -n "$DOC_ACT_FP" ] && [ -n "$DOC_NORM_CFG" ] && command -v sha256sum >/dev/null 2>&1; then
			DOC_CFG_FP=$(printf '%s' "$DOC_NORM_CFG" | sha256sum 2>/dev/null | awk '{print $1}')
			[ -n "$DOC_CFG_FP" ] && [ "$DOC_ACT_FP" != "$DOC_CFG_FP" ] && ACTIVE_NODE_MATCH="0"
		fi
	fi

	PORTS_LISTENING="1"
	if [ "$ENABLE" = "1" ]; then
		if is_elf_binary /koolshare/merlinray/bin/xray || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
			if ! tcp_port_up 3333 || ! tcp_port_up 23456 || ! tcp_port_up 7914; then
				PORTS_LISTENING="0"
			fi
		fi
		if is_elf_binary /koolshare/merlinray/bin/chinadns-ng || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
			if ! udp_port_up 7913; then
				PORTS_LISTENING="0"
			fi
		fi
	fi

	LOCAL_HEALTHY="1"
	if [ "$ENABLE" = "1" ]; then
		if [ -z "$XRAY_PID" ] || [ -z "$CDNS_PID" ] || [ "$CFG_OK" != "1" ] || [ "$DISK_CFG_HAS_7914" != "1" ] || [ "$LOADED_CFG_MATCH" != "1" ] || [ "$ACTIVE_NODE_MATCH" != "1" ] || [ "$PORTS_LISTENING" != "1" ]; then
			LOCAL_HEALTHY="0"
		fi
	else
		if [ "$XRAY_BIN_OK" != "1" ] || [ "$CDNS_BIN_OK" != "1" ]; then
			LOCAL_HEALTHY="0"
		fi
	fi

	detect_dns_frontend
	DNS_FRONT_OK="skip"
	DNS_DIRECT_OK="skip"
	DNS_TRUST_OK="skip"
	UPSTREAM_OK="skip"
	DO_NET_PROBE="0"
	if is_elf_binary /koolshare/merlinray/bin/xray || is_elf_binary /koolshare/merlinray/bin/chinadns-ng || is_elf_binary /koolshare/bin/xray || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		DO_NET_PROBE="1"
	fi

	WAN_DNS=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}' || true)
	case "$WAN_DNS" in ''|127.*|0.0.0.0) WAN_DNS="223.5.5.5" ;; esac
	P_DIRECT_HOST="${MR_PROBE_DIRECT_HOST:-$WAN_DNS}"
	P_DIRECT_PORT="${MR_PROBE_DIRECT_PORT:-53}"

	if [ "$DO_NET_PROBE" = "1" ]; then
		STALE_CFG="0"
		if [ "$ENABLE" != "1" ] && [ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]; then
			for active_cf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf; do
				if [ -r "$active_cf" ] && grep -Eq '(merlinray\.conf|127\.0\.0\.1#7913)' "$active_cf" 2>/dev/null; then
					STALE_CFG="1"
				fi
			done
		fi
		PROBE_FRONT_HOSTS="${MANAGED_FRONT_HOSTS:-$FRONT_HOSTS}"
		if [ "$FRONT_PORT" = "0" ]; then
			DNS_FRONT_OK="unverified"
		elif [ "$FRONT_OWNER" = "custom" ] && [ "$ENABLE" = "1" ]; then
			DNS_FRONT_OK="unverified"
		elif [ "$STALE_CFG" = "1" ] || ! udp_host_port_up "$FRONT_HOST" "$FRONT_PORT"; then
			DNS_FRONT_OK="0"
		elif command -v python3 >/dev/null 2>&1; then
			DNS_FRONT_OK=$(python3 - "$PROBE_FRONT_HOSTS" "$FRONT_PORT" "$ENABLE" "$P_DIRECT_HOST" "$P_DIRECT_PORT" <<'PY' 2>/dev/null || echo "0"
import os, socket, struct, sys

hosts = [h for h in sys.argv[1].split() if h]
port = int(sys.argv[2])
enabled = sys.argv[3] == "1"
w_host, w_port = sys.argv[4], int(sys.argv[5])
nc = os.urandom(4).hex()

def skip_name(buf, off):
    while off < len(buf):
        ln = buf[off]
        if ln == 0:
            return off + 1
        if (ln & 0xC0) == 0xC0:
            return off + 2 if off + 1 < len(buf) else -1
        if (ln & 0xC0) != 0:
            return -1
        off += 1 + ln
    return -1

def valid_dns_ip(r, tx):
    if len(r) < 28 or r[:2] != tx or (r[2] & 0x80) == 0 or (r[3] & 0x0F) != 0:
        return False
    qdc = int.from_bytes(r[4:6], "big")
    anc = int.from_bytes(r[6:8], "big")
    if qdc < 1 or anc < 1:
        return False
    off = 12
    for _ in range(qdc):
        off = skip_name(r, off)
        if off < 0 or off + 4 > len(r):
            return False
        off += 4
    for _ in range(anc):
        off = skip_name(r, off)
        if off < 0 or off + 10 > len(r):
            break
        rtype, rclass, _ttl, rdlen = struct.unpack("!HHIH", r[off:off + 10])
        off += 10
        if off + rdlen > len(r):
            break
        rdata = r[off:off + rdlen]
        off += rdlen
        if rclass == 1:
            if rtype == 1 and rdlen == 4 and rdata != b"\x00\x00\x00\x00":
                return True
            if rtype == 28 and rdlen == 16 and rdata != (b"\x00" * 16):
                return True
    return False

def q(h, p, name):
    tx = os.urandom(2)
    lbl = b"".join(bytes((len(x),)) + x.encode("ascii") for x in name.split("."))
    pkt = tx + struct.pack("!HHHHH", 0x0100, 1, 0, 0, 0) + lbl + b"\x00\x00\x01\x00\x01"
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(1.2)
    try:
        s.sendto(pkt, (h, p))
        r, _ = s.recvfrom(2048)
        return valid_dns_ip(r, tx)
    except OSError:
        return False
    finally:
        s.close()

all_ok = True
for fh in hosts:
    if enabled:
        if not any(q(fh, port, n) for n in ("www.qq.com", f"inside{nc}.example.test", "www.google.com", f"mrprobe-{nc}.github.io")):
            all_ok = False
            break
    else:
        if not any(q(fh, port, n) for n in (f"inside{nc}.example.test", "www.qq.com", "www.baidu.com")):
            all_ok = False
            break
        split_names = (f"listed{nc}.0rz.tw", f"mrprobe-{nc}.github.io")
        if not any(q(fh, port, n) for n in split_names):
            if any(q(w_host, w_port, n) for n in split_names):
                all_ok = False
                break
print("1" if all_ok else "0")
PY
)
			[ -z "$DNS_FRONT_OK" ] && DNS_FRONT_OK="0"
		else
			NC_SH=$(fresh_nonce)
			DNS_FRONT_OK="1"
			for fh in $PROBE_FRONT_HOSTS; do
				if ! udp_host_port_up "$fh" "$FRONT_PORT"; then
					DNS_FRONT_OK="0"
					break
				fi
				if [ "$ENABLE" = "1" ]; then
					fh_ok="0"
					f_any_unver="0"
					for fqd in "www.qq.com" "inside${NC_SH}.example.test" "www.google.com" "mrprobe-${NC_SH}.github.io"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$fqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_ok="1"
							break
						elif [ "$LAST_DNS_PROBE" = "unverified" ]; then
							f_any_unver="1"
						fi
					done
					if [ "$fh_ok" != "1" ]; then
						if [ "$f_any_unver" = "1" ]; then
							DNS_FRONT_OK="unverified"
						else
							DNS_FRONT_OK="0"
						fi
						break
					fi
				else
					fh_plain="0"
					f_any_unver="0"
					for fqd in "inside${NC_SH}.example.test" "www.qq.com" "www.baidu.com"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$fqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_plain="1"
							break
						elif [ "$LAST_DNS_PROBE" = "unverified" ]; then
							f_any_unver="1"
						fi
					done
					if [ "$fh_plain" != "1" ]; then
						if [ "$f_any_unver" = "1" ]; then
							DNS_FRONT_OK="unverified"
						else
							DNS_FRONT_OK="0"
						fi
						break
					fi
					fh_split="0"
					for sqd in "listed${NC_SH}.0rz.tw" "mrprobe-${NC_SH}.github.io"; do
						dns_probe_host_port "$fh" "$FRONT_PORT" "$sqd"
						if [ "$LAST_DNS_PROBE" = "1" ]; then
							fh_split="1"
							break
						fi
					done
					if [ "$fh_split" != "1" ]; then
						for sqd in "listed${NC_SH}.0rz.tw" "mrprobe-${NC_SH}.github.io"; do
							dns_probe_host_port "$P_DIRECT_HOST" "$P_DIRECT_PORT" "$sqd"
							if [ "$LAST_DNS_PROBE" = "1" ]; then
								DNS_FRONT_OK="0"
								break
							fi
						done
						[ "$DNS_FRONT_OK" = "0" ] && break
					fi
				fi
			done
		fi
		if [ "$ENABLE" = "1" ] && [ "$FRONT_OWNER" = "custom" ] && [ "$DNS_FRONT_OK" = "1" ]; then
			DNS_FRONT_OK="unverified"
		fi
		if [ "$DNS_FRONT_OK" = "1" ]; then
			dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
			dbus remove mr_wd_front_cooldown >/dev/null 2>&1 || true
			rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
			case "$ROLLBACK_REASON" in
				*:dns_restore_failed)
					ROLLBACK_REASON="${ROLLBACK_REASON%:dns_restore_failed}"
					dbus set mr_rollback_reason="$ROLLBACK_REASON" >/dev/null 2>&1 || true
					;;
			esac
		fi
	fi

	if [ "$ENABLE" = "1" ] && [ "$DO_NET_PROBE" = "1" ]; then
		P_CDNS_PORT="${MR_PROBE_CDNS_PORT:-7913}"
		P_SOCKS_PORT="${MR_PROBE_SOCKS_PORT:-23456}"
		P_UP_HOST="${MR_PROBE_UPSTREAM_HOST:-8.8.8.8}"
		P_UP_PORT="${MR_PROBE_UPSTREAM_PORT:-53}"

		if command -v python3 >/dev/null 2>&1; then
			PROBE_OUT=$(python3 - "$LOCAL_HEALTHY" "$P_DIRECT_HOST" "$P_DIRECT_PORT" "$P_CDNS_PORT" "$P_SOCKS_PORT" "$P_UP_HOST" "$P_UP_PORT" <<'PY' 2>/dev/null || echo "0 0 0"
import os, socket, struct, sys

loc_ok, d_host, d_port, c_port, s_port, u_host, u_port = (
    sys.argv[1] == "1", sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), sys.argv[6], int(sys.argv[7])
)

def make_q(name):
    tx = os.urandom(2)
    lbl = b"".join(bytes((len(x),)) + x.encode("ascii") for x in name.split("."))
    return tx, tx + struct.pack("!HHHHH", 0x0100, 1, 0, 0, 0) + lbl + b"\x00\x00\x01\x00\x01"

def skip_name(buf, off):
    while off < len(buf):
        ln = buf[off]
        if ln == 0:
            return off + 1
        if (ln & 0xC0) == 0xC0:
            return off + 2 if off + 1 < len(buf) else -1
        if (ln & 0xC0) != 0:
            return -1
        off += 1 + ln
    return -1

def valid_dns(r, tx):
    if len(r) < 28 or r[:2] != tx or (r[2] & 0x80) == 0 or (r[3] & 0x0F) != 0:
        return False
    qdc = int.from_bytes(r[4:6], "big")
    anc = int.from_bytes(r[6:8], "big")
    if qdc < 1 or anc < 1:
        return False
    off = 12
    for _ in range(qdc):
        off = skip_name(r, off)
        if off < 0 or off + 4 > len(r):
            return False
        off += 4
    for _ in range(anc):
        off = skip_name(r, off)
        if off < 0 or off + 10 > len(r):
            break
        rtype, rclass, _ttl, rdlen = struct.unpack("!HHIH", r[off:off + 10])
        off += 10
        if off + rdlen > len(r):
            break
        rdata = r[off:off + rdlen]
        off += rdlen
        if rclass == 1:
            if rtype == 1 and rdlen == 4 and rdata != b"\x00\x00\x00\x00":
                return True
            if rtype == 28 and rdlen == 16 and rdata != (b"\x00" * 16):
                return True
    return False

def udp_q_any(host, port, names, timeout=1.3):
    for name in names:
        tx, pkt = make_q(name)
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(timeout)
        try:
            s.sendto(pkt, (host, port))
            r, _ = s.recvfrom(2048)
            return "1" if valid_dns(r, tx) else "0"
        except socket.timeout:
            continue
        except OSError:
            return "0"
        finally:
            s.close()
    return "0"

def recv_n(s, n):
    b = b""
    while len(b) < n:
        c = s.recv(n - len(b))
        if not c:
            return b""
        b += c
    return b

def socks5_tcp_dns(socks_port, target_ip, target_port, name, timeout=2.5):
    tx, pkt = make_q(name)
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(timeout)
    try:
        s.connect(("127.0.0.1", socks_port))
        s.sendall(b"\x05\x01\x00")
        if recv_n(s, 2) != b"\x05\x00":
            return "0"
        req = b"\x05\x01\x00\x01" + socket.inet_aton(target_ip) + struct.pack("!H", target_port)
        s.sendall(req)
        rep = recv_n(s, 10)
        if len(rep) < 10 or rep[1] != 0:
            return "0"
        s.sendall(struct.pack("!H", len(pkt)) + pkt)
        lh = recv_n(s, 2)
        if len(lh) < 2:
            return "0"
        body = recv_n(s, struct.unpack("!H", lh)[0])
        return "1" if valid_dns(body, tx) else "0"
    except OSError:
        return "0"
    finally:
        s.close()

d_res = udp_q_any(d_host, d_port, ("www.qq.com",), 1.5)
if loc_ok:
    t_res = udp_q_any("127.0.0.1", c_port, ("www.google.com", "www.google.com.hk", "www.google.co.jp", "www.google.co.uk", "www.google.de"), 1.2)
    u_res = socks5_tcp_dns(s_port, u_host, u_port, "www.google.com", 2.5)
else:
    t_res, u_res = "0", "0"
print(f"{d_res} {t_res} {u_res}")
PY
)
			DNS_DIRECT_OK=$(printf '%s' "$PROBE_OUT" | awk '{print $1}')
			DNS_TRUST_OK=$(printf '%s' "$PROBE_OUT" | awk '{print $2}')
			UPSTREAM_OK=$(printf '%s' "$PROBE_OUT" | awk '{print $3}')
			[ -z "$DNS_DIRECT_OK" ] && DNS_DIRECT_OK="0"
			[ -z "$DNS_TRUST_OK" ] && DNS_TRUST_OK="0"
			[ -z "$UPSTREAM_OK" ] && UPSTREAM_OK="0"
		else
			dns_probe_host_port "$P_DIRECT_HOST" "$P_DIRECT_PORT" "www.qq.com"
			DNS_DIRECT_OK="$LAST_DNS_PROBE"
			if [ "$LOCAL_HEALTHY" = "1" ]; then
				dns_probe_host_port "127.0.0.1" "$P_CDNS_PORT" "www.google.com"
				DNS_TRUST_OK="$LAST_DNS_PROBE"
				if command -v curl >/dev/null 2>&1; then
					if curl -4fsSI --connect-timeout 3 --max-time 5 -x "socks5h://127.0.0.1:${P_SOCKS_PORT}" "https://cp.cloudflare.com/generate_204" >/dev/null 2>&1 || \
					   curl -4fsSI --connect-timeout 3 --max-time 5 -x "socks5h://127.0.0.1:${P_SOCKS_PORT}" "https://www.google.com/generate_204" >/dev/null 2>&1; then
						UPSTREAM_OK="1"
					else
						UPSTREAM_OK="0"
					fi
				else
					UPSTREAM_OK="unverified"
				fi
			else
				DNS_TRUST_OK="0"
				UPSTREAM_OK="0"
			fi
		fi
	fi

	if [ "$ENABLE" = "1" ]; then
		if [ "$LOCAL_HEALTHY" != "1" ]; then
			HEALTH_STATE="local_fault"
			HEALTHY="0"
		elif [ "$DNS_TRUST_OK" = "0" ] || [ "$UPSTREAM_OK" = "0" ]; then
			HEALTH_STATE="degraded_upstream"
			HEALTHY="0"
		elif [ "$DNS_DIRECT_OK" = "0" ] && [ "$ROUTING_MODE" != "global" ]; then
			HEALTH_STATE="degraded_direct_dns"
			HEALTHY="0"
		elif [ "$DNS_FRONT_OK" = "0" ]; then
			HEALTH_STATE="degraded_dns_frontend"
			HEALTHY="0"
		elif [ "$DNS_TRUST_OK" = "unverified" ] || [ "$UPSTREAM_OK" = "unverified" ] || [ "$DNS_FRONT_OK" = "unverified" ] || { [ "$DNS_DIRECT_OK" = "unverified" ] && [ "$ROUTING_MODE" != "global" ]; }; then
			HEALTH_STATE="unverified_probe"
			HEALTHY="0"
		else
			HEALTH_STATE="healthy"
			HEALTHY="1"
		fi
	else
		RESTORE_FAIL_FLAG=$(dbus get mr_dns_restore_failed 2>/dev/null | tr -d '\r\n ')
		if [ "$DNS_FRONT_OK" = "1" ] && [ "$RESTORE_FAIL_FLAG" = "1" ]; then
			dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
			RESTORE_FAIL_FLAG=""
		fi
		if [ "$DNS_FRONT_OK" = "0" ] || [ "$RESTORE_FAIL_FLAG" = "1" ]; then
			HEALTH_STATE="dns_restore_failed"
			HEALTHY="0"
		elif [ "$LOCAL_HEALTHY" != "1" ]; then
			if [ "$LEGACY_LAYOUT" = "1" ]; then
				if [ "$DNS_FRONT_OK" = "1" ]; then
					HEALTH_STATE="legacy_disabled_dns_ok"
				else
					HEALTH_STATE="unverified_probe"
				fi
			else
				HEALTH_STATE="local_fault"
			fi
			HEALTHY="0"
		elif [ "$DNS_FRONT_OK" = "unverified" ] && [ "$FRONT_PORT" != "0" ]; then
			HEALTH_STATE="unverified_probe"
			HEALTHY="0"
		else
			HEALTH_STATE="disabled"
			HEALTHY="1"
		fi
	fi

	printf 'MODEL=%s\nARCH=%s\nKERNEL=%s\nPLATFORM=%s\nJFFS_FREE_KB=%s\nINSTALLED_VERSION=%s\nENABLED=%s\nROUTING_MODE=%s\nNODE_COUNT=%s\nXRAY_BIN_OK=%s\nCDNS_BIN_OK=%s\nLEGACY_LAYOUT=%s\nXRAY_PID=%s\nCDNS_PID=%s\nDISK_CFG_HAS_7914=%s\nLOADED_CFG_MATCH=%s\nACTIVE_NODE_MATCH=%s\nPORTS_LISTENING=%s\nCONFIG_VALID=%s\nLOCAL_HEALTHY=%s\nDNS_FRONT_PORT=%s\nDNS_FRONT_OWNER=%s\nDNS_FRONT_OK=%s\nDNS_DIRECT_OK=%s\nDNS_TRUST_OK=%s\nUPSTREAM_OK=%s\nHEALTH_STATE=%s\nHEALTHY=%s\n' \
		"${MODEL:-unknown}" "$UNAME_M" "$KVER" "$PLAT" "${JFFS_KB:-unknown}" "${INST_VER:-none}" "$ENABLE" "$ROUTING_MODE" "$NODES" \
		"$XRAY_BIN_OK" "$CDNS_BIN_OK" "$LEGACY_LAYOUT" "${XRAY_PID:-none}" "${CDNS_PID:-none}" "$DISK_CFG_HAS_7914" "$LOADED_CFG_MATCH" "$ACTIVE_NODE_MATCH" "$PORTS_LISTENING" "$CFG_OK" \
		"$LOCAL_HEALTHY" "$FRONT_PORT" "$FRONT_OWNER" "$DNS_FRONT_OK" "$DNS_DIRECT_OK" "$DNS_TRUST_OK" "$UPSTREAM_OK" "$HEALTH_STATE" "$HEALTHY"

	[ "$HEALTHY" = "1" ] || return 1
}

if [ "$ACTION" = "doctor" ]; then
	run_doctor
	exit $?
fi

if [ "$ACTION" = "uninstall" ]; then
	[ -x /koolshare/scripts/uninstall_merlinray.sh ] || die "未检测到已安装的 MerlinV2Ray。"
	/bin/sh /koolshare/scripts/uninstall_merlinray.sh
	exit 0
fi

detect_router_platform
if [ "$TARGET_VER" = "latest" ]; then
	REF_PATH="latest"
else
	case "$TARGET_VER" in *[!0-9.]*|'') die "非法版本号：${TARGET_VER}" ;; esac
	REF_PATH="v${TARGET_VER}"
fi

PKG_FILE="merlinray_${PLAT}.tar.gz"
WORK="/tmp/merlinray_ssh.$$"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT INT TERM

log "识别机型 ${MODEL:-ASUS} (${UNAME_M} / Linux ${KVER}) -> 匹配离线包 ${PKG_FILE} (${REF_PATH})"
fetch_file "${DL_BASE}/${REF_PATH}/sha256sum.txt" "${WORK}/sha256sum.txt" || die "无法获取校验清单 ${DL_BASE}/${REF_PATH}/sha256sum.txt"
EXP_SHA=$(awk -v f="$PKG_FILE" '$2 == f || $2 == "*"f {print $1; exit}' "${WORK}/sha256sum.txt")
[ -n "$EXP_SHA" ] || die "校验清单中未找到 ${PKG_FILE}"

log "正在经国内边缘加速源下载 ${PKG_FILE}..."
fetch_file "${DL_BASE}/${REF_PATH}/${PKG_FILE}" "${WORK}/${PKG_FILE}" || die "下载 ${PKG_FILE} 失败"
ACT_SHA=$(calc_sha256 "${WORK}/${PKG_FILE}")
[ "$ACT_SHA" = "$EXP_SHA" ] || die "SHA-256 校验失败（期望 ${EXP_SHA}，实际 ${ACT_SHA}）"
log "SHA-256 校验通过：${ACT_SHA}"

rm -rf /tmp/merlinray
tar -xzf "${WORK}/${PKG_FILE}" -C /tmp
/bin/sh /tmp/merlinray/install.sh

if [ -n "$PROXY_MODE" ]; then
	case "$PROXY_MODE" in
		gfw|chn|global) dbus set mr_mode="$PROXY_MODE" ;;
		*) die "不支持的分流模式：${PROXY_MODE}（可选 gfw | chn | global）" ;;
	esac
fi

if [ -n "$SUB_URL" ]; then
	dbus set mr_sub_url="$SUB_URL"
fi

if [ -n "$NODE_URI" ]; then
	ENC_URI=$(printf '%s' "$NODE_URI" | base64 | tr -d '\r\n ')
	dbus set mr_manual_uris="$ENC_URI"
fi

if [ -n "$SUB_URL" ] || [ -n "$NODE_URI" ]; then
	log "正在导入节点并启动透明代理..."
	/bin/sh /koolshare/scripts/mr_sub.sh sync
	/bin/sh /koolshare/scripts/mr_config.sh start
fi

run_doctor
