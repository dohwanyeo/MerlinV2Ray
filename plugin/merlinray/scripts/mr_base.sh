#!/bin/sh
# Shared POSIX helpers for MerlinV2Ray scripts (BusyBox ash compatible)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

MR_DIR="/koolshare/merlinray"
MR_BIN_DIR="$MR_DIR/bin"
MR_XRAY_BIN="$MR_BIN_DIR/xray"
MR_CDNS_BIN="$MR_BIN_DIR/chinadns-ng"
MR_RULES="$MR_DIR/rules"
MR_XRAY_JSON="$MR_DIR/xray.json"
MR_NODES_TSV="$MR_DIR/nodes.tsv"
MR_LOG="/tmp/upload/mr_log.txt"
MR_LOCK="/var/lock/merlinray.lock"
if [ -d /var/run ] && [ -w /var/run ]; then
	MR_PID_DIR="/var/run"
else
	MR_PID_DIR="/tmp"
fi
MR_XRAY_PIDFILE="$MR_PID_DIR/merlinray_xray.pid"
MR_CDNS_PIDFILE="$MR_PID_DIR/merlinray_cdns.pid"
MR_REDIR_PORT="3333"
MR_SOCKS_PORT="23456"
MR_DNS_PORT="7913"
MR_TRUST_DNS_PORT="7914"

echo_date() {
	printf '【%s】: %s\n' "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')" "$*"
}

if ! type http_response >/dev/null 2>&1; then
	http_response() {
		printf '%s\n' "$1" >/dev/null
	}
fi

mr_get() {
	dbus get "$1" 2>/dev/null | tr -d '\r'
}

mr_set() {
	dbus set "$1=$2" >/dev/null 2>&1
}

mr_del() {
	dbus remove "$1" >/dev/null 2>&1 || true
}

mr_is_elf() {
	bin="$1"
	[ -r "$bin" ] || return 1
	if type od >/dev/null 2>&1; then
		magic=$(dd if="$bin" bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
		[ "$magic" = "7f454c46" ] && return 0
		return 1
	fi
	head -c 4 "$bin" 2>/dev/null | grep -q "ELF"
}

mr_tcp_port_listening() {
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

mr_udp_port_listening() {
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

mr_udp_host_port_listening() {
	uh_host="$1"
	uh_port="$2"
	hex=$(printf '%04X' "$uh_port" 2>/dev/null)
	for pf in /proc/net/udp /proc/net/udp6; do
		[ -r "$pf" ] || continue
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
			if (u == ("00000000" p) || u == ("0100007F" p) || u == ("7F000001" p) || (hle != "" && (u == (hle p) || u == (hbe p))) || u == ("00000000000000000000000000000000" p) || u == ("00000000000000000000000001000000" p) || u == ("00000000000000000000000000000001" p)) {
				found=1; exit
			}
		}
		END { exit(found ? 0 : 1) }' "$pf" 2>/dev/null && return 0
	done
	netstat -uln 2>/dev/null | grep -Eq "(0\.0\.0\.0|127\.0\.0\.1|${uh_host}|::)[:.]${uh_port}[ \t]" && return 0
	return 1
}

mr_verify_xray_schema() {
	cfg="$1"
	[ -s "$cfg" ] || return 1
	grep -q '"dns-tunnel"' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_TRUST_DNS_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_REDIR_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_SOCKS_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"outboundTag"[ \t]*:[ \t]*"proxy"' "$cfg" 2>/dev/null || return 1
	return 0
}

mr_has_custom_xray_tags() {
	cfg="$1"
	[ -s "$cfg" ] || return 1
	grep -Eq '"(balancers|observatory|burstObservatory)"[ \t]*:' "$cfg" 2>/dev/null && return 0
	awk '
	{
		line = $0
		while (match(line, /"tag"[ \t]*:[ \t]*"[^"]+"/)) {
			seg = substr(line, RSTART, RLENGTH)
			line = substr(line, RSTART + RLENGTH)
			sub(/^"tag"[ \t]*:[ \t]*"/, "", seg)
			sub(/"$/, "", seg)
			if (seg != "tproxy-redir" && seg != "local-socks" && seg != "dns-tunnel" && seg != "proxy" && seg != "direct" && seg != "block") {
				found = 1
				exit
			}
		}
	}
	END { exit(found ? 0 : 1) }
	' "$cfg" 2>/dev/null
}

mr_read_owned_pid() {
	pidfile="$1"
	expected_bin="$2"
	[ -f "$pidfile" ] || return 1
	pid=$(sed -n '1p' "$pidfile" 2>/dev/null | tr -d '\r\n ')
	case "$pid" in
		''|*[!0-9]*) return 1 ;;
	esac
	kill -0 "$pid" 2>/dev/null || return 1
	if [ -r "/proc/$pid/stat" ]; then
		pstate=$(sed 's/^.*)//' "/proc/$pid/stat" 2>/dev/null | awk '{print $1}')
		[ "$pstate" = "Z" ] && return 1
	fi
	if [ -n "$expected_bin" ] && [ -r "/proc/$pid/cmdline" ]; then
		cmdline=$(tr '\000' ' ' <"/proc/$pid/cmdline" 2>/dev/null || true)
		if [ -n "$cmdline" ]; then
			case "$cmdline" in
				*"$expected_bin"*|*"/merlinray/bin/"*) ;;
				*) return 1 ;;
			esac
		fi
	fi
	printf '%s\n' "$pid"
	return 0
}

mr_kill_owned() {
	pidfile="$1"
	expected_bin="$2"
	pid=$(mr_read_owned_pid "$pidfile" "$expected_bin" || true)
	if [ -n "$pid" ]; then
		kill "$pid" >/dev/null 2>&1 || true
		w=0
		while [ "$w" -lt 5 ]; do
			kill -0 "$pid" 2>/dev/null || break
			if [ -r "/proc/$pid/stat" ]; then
				pstate=$(sed 's/^.*)//' "/proc/$pid/stat" 2>/dev/null | awk '{print $1}')
				[ "$pstate" = "Z" ] && break
			fi
			sleep 1
			w=$((w + 1))
		done
		kill -9 "$pid" >/dev/null 2>&1 || true
	fi
	rm -f "$pidfile" >/dev/null 2>&1 || true
}

mr_sha256() {
	file="$1"
	[ -f "$file" ] || return 1
	if type sha256sum >/dev/null 2>&1; then
		sha256sum "$file" 2>/dev/null | awk '{print $1}'
	elif type openssl >/dev/null 2>&1; then
		openssl dgst -sha256 "$file" 2>/dev/null | awk '{print $NF}'
	else
		return 1
	fi
}

mr_runtime_ports_ok() {
	if mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
		mr_tcp_port_listening "$MR_REDIR_PORT" || return 1
		mr_tcp_port_listening "$MR_SOCKS_PORT" || return 1
		mr_tcp_port_listening "$MR_TRUST_DNS_PORT" || return 1
	fi
	if mr_is_elf "$MR_CDNS_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
		mr_udp_port_listening "$MR_DNS_PORT" || return 1
	fi
	return 0
}

mr_check_runtime_health() {
	hxpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	hcpid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
	[ -n "$hxpid" ] && [ -n "$hcpid" ] || return 1
	mr_verify_xray_schema "$MR_XRAY_JSON" || return 1
	hdisk=$(mr_sha256 "$MR_XRAY_JSON" || true)
	hload=$(mr_get mr_loaded_cfg_hash)
	[ -n "$hdisk" ] && [ "$hdisk" = "$hload" ] || return 1
	mr_runtime_ports_ok || return 1
	return 0
}

mr_run_short_timeout() {
	if type timeout >/dev/null 2>&1 && timeout 1 true >/dev/null 2>&1; then
		timeout 3 "$@"
		return $?
	fi
	"$@"
}

mr_parse_nslookup_answer() {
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

mr_probe_dns_one() {
	pdo_host="$1"
	pdo_port="$2"
	pdo_qname="$3"
	if type python3 >/dev/null 2>&1; then
		python3 - "$pdo_host" "$pdo_port" "$pdo_qname" <<'PY' 2>/dev/null || printf '0\n'
import os, socket, struct, sys
host, port, name = sys.argv[1], int(sys.argv[2]), sys.argv[3]
tx = os.urandom(2)
lbl = b"".join(bytes((len(x),)) + x.encode("ascii") for x in name.split("."))
pkt = tx + struct.pack("!HHHHH", 0x0100, 1, 0, 0, 0) + lbl + b"\x00\x00\x01\x00\x01"
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.settimeout(1.5)
try:
    s.sendto(pkt, (host, port))
    r, _ = s.recvfrom(2048)
    ok = len(r) >= 28 and r[:2] == tx and (r[2] & 0x80) != 0 and (r[3] & 0x0f) == 0 and int.from_bytes(r[6:8], "big") >= 1
    print("1" if ok else "0")
except OSError:
    print("0")
finally:
    s.close()
PY
		return 0
	fi
	if type dig >/dev/null 2>&1; then
		pdo_ans=$(mr_run_short_timeout dig +time=2 +tries=1 +short -p "$pdo_port" "@${pdo_host}" "$pdo_qname" A 2>/dev/null || true)
		if printf '%s\n' "$pdo_ans" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' && ! printf '%s\n' "$pdo_ans" | grep -qx '0.0.0.0'; then
			printf '1\n'
		else
			printf '0\n'
		fi
		return 0
	fi
	if type nslookup >/dev/null 2>&1; then
		pdo_rc=0
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			if nslookup --help 2>&1 | grep -Fq -- '-type='; then
				pdo_out=$(mr_run_short_timeout nslookup -type=a "$pdo_qname" "${pdo_host}:${pdo_port}" 2>&1) || pdo_rc=$?
			else
				pdo_out=$(mr_run_short_timeout nslookup "$pdo_qname" "${pdo_host}:${pdo_port}" 2>&1) || pdo_rc=$?
			fi
		else
			pdo_out=$(mr_run_short_timeout nslookup "-port=${pdo_port}" -timeout=2 -retry=1 "$pdo_qname" "$pdo_host" 2>&1) || pdo_rc=$?
		fi
		mr_parse_nslookup_answer "$pdo_out" "$pdo_host" "$pdo_port" "$pdo_rc"
		return 0
	fi
	printf 'unverified\n'
}

mr_detect_dns_frontend() {
	MR_FRONT_HOST="127.0.0.1"
	MR_FRONT_PORT="53"
	MR_FRONT_CUSTOM="0"
	MR_FRONT_OWNER="firmware"

	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! mr_is_elf "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shost=$(sed -n 's/.*--listen-address=\([0-9.][0-9.]*\).*/\1/p' "$svc_bin" 2>/dev/null | head -n 1)
		[ -n "$sp" ] && MR_FRONT_PORT="$sp"
		[ -n "$shost" ] && MR_FRONT_HOST="$shost"
	else
		cfg_port=""
		for dcf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf /jffs/configs/dnsmasq.conf.add; do
			[ -r "$dcf" ] || continue
			cp_val=$(sed -n 's/^[ \t]*port[ \t]*=[ \t]*\([0-9][0-9]*\).*/\1/p' "$dcf" 2>/dev/null | tail -n 1)
			[ -n "$cp_val" ] && cfg_port="$cp_val"
		done
		if [ "$cfg_port" = "0" ]; then
			MR_FRONT_PORT="0"
			MR_FRONT_CUSTOM="1"
		elif [ -n "$cfg_port" ]; then
			MR_FRONT_PORT="$cfg_port"
		else
			for pdir in /proc/[0-9]*; do
				[ -r "$pdir/comm" ] || continue
				[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
				pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
				pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
				if [ -n "$pp" ]; then
					MR_FRONT_PORT="$pp"
					break
				fi
			done
		fi
	fi

	[ -n "${MR_PROBE_FRONT_HOST:-}" ] && MR_FRONT_HOST="$MR_PROBE_FRONT_HOST"
	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && MR_FRONT_PORT="$MR_PROBE_FRONT_PORT"

	if [ "$MR_FRONT_PORT" = "0" ]; then
		MR_FRONT_CUSTOM="1"
	else
		fhex=$(printf '%04X' "$MR_FRONT_PORT" 2>/dev/null || true)
		if [ -n "$fhex" ]; then
			inodes=""
			for upf in /proc/net/udp /proc/net/udp6; do
				[ -r "$upf" ] || continue
				in_part=$(awk -v h="$MR_FRONT_HOST" -v p=":${fhex}" '
				BEGIN {
					n = split(h, o, ".")
					if (n == 4) {
						hle = sprintf("%02X%02X%02X%02X", o[4]+0, o[3]+0, o[2]+0, o[1]+0)
						hbe = sprintf("%02X%02X%02X%02X", o[1]+0, o[2]+0, o[3]+0, o[4]+0)
					} else { hle = ""; hbe = "" }
				}
				NR > 1 && $10 != "0" {
					u = toupper($2)
					if (u == ("00000000" p) || u == ("0100007F" p) || u == ("7F000001" p) || (hle != "" && (u == (hle p) || u == (hbe p))) || u == ("00000000000000000000000000000000" p) || u == ("00000000000000000000000001000000" p) || u == ("00000000000000000000000000000001" p)) {
						print $10
					}
				}' "$upf" 2>/dev/null || true)
				[ -n "$in_part" ] && inodes="${inodes} ${in_part}"
			done
			for ino in $inodes; do
				for fd in /proc/[0-9]*/fd/*; do
					[ -L "$fd" ] || continue
					lnk=$(readlink "$fd" 2>/dev/null || true)
					if [ "$lnk" = "socket:[${ino}]" ]; then
						opdir=${fd%/fd/*}
						ocomm=$(tr -d '\r\n ' <"$opdir/comm" 2>/dev/null || true)
						if [ -n "$ocomm" ] && [ "$ocomm" != "dnsmasq" ]; then
							MR_FRONT_CUSTOM="1"
						fi
					fi
				done
			done
		fi
	fi

	if [ "$MR_FRONT_CUSTOM" = "1" ]; then
		MR_FRONT_OWNER="custom"
	elif [ -s /jffs/configs/dnsmasq.d/merlinray.conf ] && { grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null || grep -q "conf-dir=/jffs/configs/dnsmasq.d" /etc/dnsmasq.conf 2>/dev/null; }; then
		MR_FRONT_OWNER="plugin"
	else
		MR_FRONT_OWNER="firmware"
	fi
}

mr_probe_dns_frontend() {
	mr_detect_dns_frontend
	if [ "$MR_FRONT_PORT" = "0" ]; then
		printf 'unverified\n'
		return 0
	fi
	any_unver="0"
	for qd in www.qq.com inside00.example.test www.google.com; do
		r=$(mr_probe_dns_one "$MR_FRONT_HOST" "$MR_FRONT_PORT" "$qd" | tr -d '\r\n ')
		if [ "$r" = "1" ]; then
			printf '1\n'
			return 0
		elif [ "$r" = "unverified" ]; then
			any_unver="1"
		fi
	done
	if [ "$any_unver" = "1" ]; then
		printf 'unverified\n'
	else
		printf '0\n'
	fi
}

mr_restart_and_verify_dnsmasq() {
	MR_DNS_RESTORE_RESULT="failed"
	mr_detect_dns_frontend
	if [ "$MR_FRONT_PORT" = "0" ]; then
		if service restart_dnsmasq >/dev/null 2>&1; then
			mr_del mr_dns_restore_failed
			MR_DNS_RESTORE_RESULT="unverified"
			return 0
		fi
		mr_set mr_dns_restore_failed "1"
		return 1
	fi
	if [ "$MR_FRONT_OWNER" = "custom" ]; then
		mr_del mr_dns_restore_failed
		MR_DNS_RESTORE_RESULT="custom_preserved"
		return 0
	fi
	need_live_verify="0"
	if mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		need_live_verify="1"
	fi
	r_try=1
	while [ "$r_try" -le 3 ]; do
		svc_rc=0
		service restart_dnsmasq >/dev/null 2>&1 || svc_rc=$?
		if [ "$svc_rc" -eq 0 ]; then
			if [ "$need_live_verify" = "0" ]; then
				mr_del mr_dns_restore_failed
				MR_DNS_RESTORE_RESULT="restored"
				return 0
			fi
			mr_detect_dns_frontend
			w_i=0
			while [ "$w_i" -lt 5 ]; do
				mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT" && break
				sleep 0.1 2>/dev/null || sleep 1
				w_i=$((w_i + 1))
			done
			if mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
				fp_res=$(mr_probe_dns_frontend | tr -d '\r\n ')
				if [ "$fp_res" = "1" ]; then
					mr_del mr_dns_restore_failed
					MR_DNS_RESTORE_RESULT="restored"
					return 0
				elif [ "$fp_res" = "unverified" ]; then
					mr_del mr_dns_restore_failed
					MR_DNS_RESTORE_RESULT="unverified"
					return 0
				fi
			fi
		fi
		if [ "$r_try" -lt 3 ]; then
			sleep 0.25 2>/dev/null || sleep 1
		fi
		r_try=$((r_try + 1))
	done
	mr_set mr_dns_restore_failed "1"
	MR_DNS_RESTORE_RESULT="failed"
	return 1
}

mr_b64_decode() {
	awk '{
		gsub(/[ \t\r\n]/, "", $0)
		gsub(/-/, "+", $0)
		gsub(/_/, "/", $0)
		rem = length($0) % 4
		if (rem == 2) $0 = $0 "=="
		else if (rem == 3) $0 = $0 "="
		print $0
	}' | {
		if base64 -d >/dev/null 2>&1 </dev/null; then
			base64 -d 2>/dev/null
		elif openssl enc -d -base64 >/dev/null 2>&1 </dev/null; then
			openssl enc -d -base64 -A 2>/dev/null
		else
			base64 -D 2>/dev/null
		fi
	}
}

mr_socks_listening() {
	mr_tcp_port_listening "$MR_SOCKS_PORT"
}

mr_dns_listening() {
	mr_udp_port_listening "$MR_DNS_PORT"
}

mr_fetch_url() {
	url="$1"
	dest="$2"
	curl_bin="curl"
	[ -x /usr/sbin/curl ] && curl_bin="/usr/sbin/curl"
	[ -x /koolshare/bin/curl ] && curl_bin="/koolshare/bin/curl"
	set -- -4fsSL --connect-timeout 10 --max-time 45 -A "MerlinV2Ray/1.0.5"
	for ca in /etc/ssl/certs/ca-certificates.crt /rom/etc/ssl/certs/ca-certificates.crt; do
		if [ -s "$ca" ]; then
			set -- "$@" --cacert "$ca"
			break
		fi
	done
	if mr_socks_listening; then
		if "$curl_bin" "$@" -x "socks5h://127.0.0.1:${MR_SOCKS_PORT}" -o "$dest" "$url" 2>/dev/null; then
			return 0
		fi
	fi
	if "$curl_bin" "$@" -o "$dest" "$url" 2>/dev/null; then
		return 0
	fi
	if type wget >/dev/null 2>&1; then
		wget -q -T 30 -O "$dest" "$url" 2>/dev/null && return 0
	fi
	return 1
}

mr_rpc_run() {
	req_id="$1"
	shift
	mkdir -p /tmp/upload /var/lock
	exec 8>"$MR_LOCK"
	if ! flock -n 8; then
		http_response "busy"
		return 1
	fi
	: >"$MR_LOG"
	http_response "$req_id"
	"$@" >>"$MR_LOG" 2>&1
	rc=$?
	echo "XU6J03M6" >>"$MR_LOG"
	flock -u 8
	return "$rc"
}
