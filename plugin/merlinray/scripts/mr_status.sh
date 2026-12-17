#!/bin/sh
# MerlinV2Ray live dual-process status, schema/loaded-hash sync & connectivity probe

. /koolshare/scripts/mr_base.sh

probe_status() {
	xray_pid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	cdns_pid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
	xray_ver=""
	if [ -x "$MR_XRAY_BIN" ]; then
		xray_ver=$("$MR_XRAY_BIN" version 2>/dev/null | awk 'NR==1 {print $2}')
	fi

	schema_ok="false"
	mr_verify_xray_schema "$MR_XRAY_JSON" && schema_ok="true"

	disk_hash=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null || true)
	loaded_hash=$(mr_get mr_loaded_cfg_hash)
	cfg_synced="false"
	[ -n "$disk_hash" ] && [ "$disk_hash" = "$loaded_hash" ] && cfg_synced="true"

	both_up="false"
	if mr_check_runtime_health; then
		both_up="true"
	fi

	degraded="false"
	if [ "$(mr_get mr_enable)" = "1" ] && [ "$both_up" != "true" ]; then
		degraded="true"
	fi

	cn_ok="down"
	intl_ok="down"
	if [ "$1" = "check_net" ]; then
		if curl -4fsSI --connect-timeout 3 --max-time 5 "http://connectivitycheck.platform.hicloud.com/generate_204" >/dev/null 2>&1; then
			cn_ok="ok"
		fi
		if [ "$both_up" = "true" ] && curl -4fsSI --connect-timeout 4 --max-time 7 -x "socks5h://127.0.0.1:${MR_SOCKS_PORT}" "https://cp.cloudflare.com/generate_204" >/dev/null 2>&1; then
			intl_ok="ok"
		fi
	else
		[ "$both_up" = "true" ] && cn_ok="ready"
		[ "$both_up" = "true" ] && intl_ok="running"
	fi

	status_json=$(printf '{"running":%s,"degraded":%s,"schema_7914":%s,"cfg_synced":%s,"xray_pid":"%s","cdns_pid":"%s","xray_version":"%s","cn":"%s","intl":"%s","active_name":"%s","mode":"%s"}' \
		"$both_up" "$degraded" "$schema_ok" "$cfg_synced" \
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
