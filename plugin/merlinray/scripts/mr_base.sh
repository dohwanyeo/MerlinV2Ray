#!/bin/sh
# Shared POSIX helpers for MerlinV2Ray scripts (BusyBox ash compatible)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

MR_DIR="/koolshare/merlinray"
MR_RULES="$MR_DIR/rules"
MR_XRAY_JSON="$MR_DIR/xray.json"
MR_NODES_TSV="$MR_DIR/nodes.tsv"
MR_LOG="/tmp/upload/mr_log.txt"
MR_LOCK="/var/lock/merlinray.lock"
MR_REDIR_PORT="3333"
MR_SOCKS_PORT="23456"
MR_DNS_PORT="7913"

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

mr_b64_decode() {
	# Normalizes URL-safe base64 (-_ -> +/) and restores padding before decoding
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
	netstat -tuln 2>/dev/null | grep -q "127.0.0.1:${MR_SOCKS_PORT} " && return 0
	return 1
}

mr_fetch_url() {
	url="$1"
	dest="$2"
	curl_bin="curl"
	[ -x /usr/sbin/curl ] && curl_bin="/usr/sbin/curl"
	[ -x /koolshare/bin/curl ] && curl_bin="/koolshare/bin/curl"
	set -- -4fsSL --connect-timeout 10 --max-time 45 -A "MerlinV2Ray/1.0"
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

mr_sha256() {
	file="$1"
	if type sha256sum >/dev/null 2>&1; then
		sha256sum "$file" 2>/dev/null | awk '{print $1}'
	elif type openssl >/dev/null 2>&1; then
		openssl dgst -sha256 "$file" 2>/dev/null | awk '{print $NF}'
	else
		return 1
	fi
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
