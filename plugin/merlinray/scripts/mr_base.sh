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
	set -- -4fsSL --connect-timeout 10 --max-time 45 -A "MerlinV2Ray/1.0.4"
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
