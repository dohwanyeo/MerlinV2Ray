#!/bin/sh
# MerlinV2Ray live dual-process status, 4-way S1/I3 identity sync & DNS frontend probe

. /koolshare/scripts/mr_base.sh

mr_jesc() {
	mr_jesc_str "$1"
}

probe_status() {
	xray_pid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	cdns_pid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
	xray_ver=""
	if [ -x "$MR_XRAY_BIN" ]; then
		xray_ver=$("$MR_XRAY_BIN" version 2>/dev/null | awk 'NR==1 {print $2}')
	fi

	schema_ok="false"
	mr_verify_xray_schema "$MR_XRAY_JSON" && schema_ok="true"

	if mr_is_reselect_required; then
		reselect_req="1"
	else
		reselect_req="0"
	fi

	# I3: running=true iff disk, loaded_cfg_hash, atomic DBus state, and process-bound .live all agree and reselect is not pending.
	cfg_synced=false
	if [ "$reselect_req" = "0" ] && mr_config_in_sync "$xray_pid"; then
		cfg_synced=true
	fi
	runtime_ready=false
	if [ -n "$xray_pid" ] && [ -n "$cdns_pid" ] && mr_runtime_ports_ok; then
		runtime_ready=true
	fi
	both_up=false
	if [ "$runtime_ready" = true ] && [ "$cfg_synced" = true ] && [ "$schema_ok" = true ] && [ "$reselect_req" = "0" ]; then
		both_up=true
	fi
	enabled_flag="$(mr_get mr_enable)"
	dns_front_ok="skip"
	front_port="53"
	front_owner="firmware"
	if mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		mr_detect_dns_frontend
		front_port="$MR_FRONT_PORT"
		front_owner="$MR_FRONT_OWNER"
		if [ "$MR_FRONT_OWNER" = "custom" ] || [ "$MR_FRONT_PORT" = "0" ]; then
			dns_front_ok="unverified"
		elif ! mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
			dns_front_ok="0"
		elif [ "$enabled_flag" = "1" ]; then
			dns_front_ok=$(mr_probe_dns_frontend "proxy" | tr -d '\r\n ')
		else
			dns_front_ok=$(mr_probe_dns_frontend "direct" | tr -d '\r\n ')
		fi
		[ -z "$dns_front_ok" ] && dns_front_ok="0"
		if [ "$dns_front_ok" = "1" ]; then
			rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
			mr_del mr_wd_front_cooldown
			mr_del mr_dns_restore_failed
		fi
	fi

	degraded="false"
	if [ "$enabled_flag" = "1" ]; then
		if [ "$both_up" != "true" ] || [ "$dns_front_ok" = "0" ]; then
			degraded="true"
		fi
	elif [ "$dns_front_ok" = "0" ] || [ "$(mr_get mr_dns_restore_failed)" = "1" ]; then
		degraded="true"
	fi

	cn_ok="down"
	intl_ok="down"
	if [ "$1" = "check_net" ]; then
		if curl -4fsSI --connect-timeout 3 --max-time 5 "http://connectivitycheck.platform.hicloud.com/generate_204" >/dev/null 2>&1; then
			cn_ok="ok"
		fi
		if { [ "$both_up" = "true" ] || [ "$runtime_ready" = "true" ]; } && [ "$dns_front_ok" != "0" ] && curl -4fsSI --connect-timeout 4 --max-time 7 -x "socks5h://127.0.0.1:${MR_SOCKS_PORT}" "https://cp.cloudflare.com/generate_204" >/dev/null 2>&1; then
			intl_ok="ok"
		fi
	else
		[ "$both_up" = "true" ] && [ "$dns_front_ok" != "0" ] && cn_ok="ready"
		[ "$both_up" = "true" ] && [ "$dns_front_ok" != "0" ] && intl_ok="running"
	fi

	dns_restore_fail="$(mr_get mr_dns_restore_failed)"
	[ "$dns_restore_fail" = "1" ] || dns_restore_fail="0"
	[ "$enabled_flag" = "1" ] && st_en="1" || st_en="0"
	st_act_fp=""
	if [ "$reselect_req" = "1" ]; then
		st_act_id=""
		st_act_nm=""
	else
		if [ "$cfg_synced" != true ]; then
			am_id=$(mr_get mr_active_node)
			am_name=$(mr_get mr_active_name)
			am_fp=$(mr_get mr_active_fp)
		fi
		st_act_id="$(mr_jesc "$am_id")"
		st_act_nm="$(mr_jesc "$am_name")"
		st_act_fp="$(mr_jesc "$am_fp")"
	fi
	st_ver="$(mr_jesc "$(mr_get mr_node_list_ver)")"
	st_cnt="$(mr_jesc "$(mr_get mr_node_count)")"
	st_mode="$(mr_jesc "$(mr_get mr_mode)")"
	st_tbl="v1:empty"
	if [ -s "$MR_NODES_TSV" ]; then
		st_tbl=""
		tbl_sha=$(mr_sha256 "$MR_NODES_TSV" 2>/dev/null || true)
		if [ -n "$tbl_sha" ] && [ -f /tmp/.merlinray_table_ver ]; then
			tbl_c_sha=""
			tbl_c_ver=""
			read -r tbl_c_sha tbl_c_ver </tmp/.merlinray_table_ver 2>/dev/null || true
			[ "$tbl_c_sha" = "$tbl_sha" ] && st_tbl="$tbl_c_ver"
		fi
		if [ -z "$st_tbl" ]; then
			st_tbl=$(/bin/sh /koolshare/scripts/mr_sub.sh table_ver 2>/dev/null | tr -d '\r\n ')
		fi
	fi
	st_tbl="$(mr_jesc "$st_tbl")"
	status_json=$(printf '{"running":%s,"degraded":%s,"enabled":"%s","schema_7914":%s,"cfg_synced":%s,"runtime_ready":%s,"DNS_FRONT_OK":"%s","dns_front_port":"%s","dns_front_owner":"%s","dns_restore_failed":"%s","xray_pid":"%s","cdns_pid":"%s","xray_version":"%s","cn":"%s","intl":"%s","active_node":"%s","active_name":"%s","active_fp":"%s","node_list_ver":"%s","node_count":"%s","table_ver":"%s","mode":"%s","reselect_required":"%s"}' \
		"$both_up" "$degraded" "$st_en" "$schema_ok" "$cfg_synced" "$runtime_ready" \
		"$dns_front_ok" "$front_port" "$front_owner" "$dns_restore_fail" \
		"$xray_pid" "$cdns_pid" "$(mr_jesc "$xray_ver")" "$cn_ok" "$intl_ok" \
		"$st_act_id" "$st_act_nm" "$st_act_fp" "$st_ver" "$st_cnt" "$st_tbl" "$st_mode" "$reselect_req")

	# P3-8: write runtime telemetry to tmpfs RAM (/tmp) instead of DBus/skipd to avoid JFFS flash write amplification
	st_tmp="${MR_RUNTIME_STATUS_FILE}.$$"
	printf '%s\n' "$status_json" >"$st_tmp" 2>/dev/null && mv -f "$st_tmp" "$MR_RUNTIME_STATUS_FILE" 2>/dev/null || rm -f "$st_tmp" >/dev/null 2>&1 || true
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
