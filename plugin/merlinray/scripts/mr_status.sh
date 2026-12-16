#!/bin/sh
# MerlinV2Ray live status & connectivity probe

. /koolshare/scripts/mr_base.sh

probe_status() {
	xray_pid=$(pidof xray 2>/dev/null | awk '{print $1}')
	cdns_pid=$(pidof chinadns-ng 2>/dev/null | awk '{print $1}')
	xray_ver=""
	if [ -x /koolshare/bin/xray ]; then
		xray_ver=$(/koolshare/bin/xray version 2>/dev/null | awk 'NR==1 {print $2}')
	fi

	cn_ok="down"
	intl_ok="down"
	if [ "$1" = "check_net" ]; then
		if curl -4fsSI --connect-timeout 3 --max-time 5 "http://connectivitycheck.platform.hicloud.com/generate_204" >/dev/null 2>&1; then
			cn_ok="ok"
		fi
		if [ -n "$xray_pid" ] && curl -4fsSI --connect-timeout 4 --max-time 7 -x "socks5h://127.0.0.1:${MR_SOCKS_PORT}" "https://cp.cloudflare.com/generate_204" >/dev/null 2>&1; then
			intl_ok="ok"
		fi
	else
		[ -n "$xray_pid" ] && cn_ok="ready"
		[ -n "$xray_pid" ] && intl_ok="running"
	fi

	status_json=$(printf '{"running":%s,"xray_pid":"%s","cdns_pid":"%s","xray_version":"%s","cn":"%s","intl":"%s","active_name":"%s","mode":"%s"}' \
		"$( [ -n "$xray_pid" ] && echo true || echo false )" \
		"$xray_pid" "$cdns_pid" "$xray_ver" "$cn_ok" "$intl_ok" \
		"$(mr_get mr_active_name)" "$(mr_get mr_mode)")

	mr_set mr_runtime_status "$status_json"
	if [ -n "$2" ]; then
		http_response "$status_json"
	else
		printf '%s\n' "$status_json"
	fi
}

case "$1" in
	probe) probe_status "$2" ;;
	*)
		if [ "$2" = "net" ]; then
			probe_status "check_net" "$1"
		else
			probe_status "fast" "$1"
		fi
		;;
esac
