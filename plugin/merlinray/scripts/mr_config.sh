#!/bin/sh
# MerlinV2Ray transparent proxy controller (iptables NAT/filter + ipset + chinadns-ng TCP tunnel + exponential-backoff watchdog)

. /koolshare/scripts/mr_base.sh

resolve_host_ipv4() {
	host="$1"
	case "$host" in
		*[!0-9.]*)
			if type nslookup >/dev/null 2>&1; then
				nslookup "$host" 223.5.5.5 2>/dev/null | awk '/^Address/ && !/223\.5\.5\.5/ {print $NF}' | grep -Eo '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | sed -n '1p'
			elif type ping >/dev/null 2>&1; then
				ping -c 1 -W 2 "$host" 2>/dev/null | sed -n '1s/.*(\([0-9.]*\)).*/\1/p'
			fi
			;;
		*)
			printf '%s\n' "$host"
			;;
	esac
}

mr_detect_lan_iface() {
	if [ -n "${MR_LAN_IFACE:-}" ] && [ -d "/sys/class/net/${MR_LAN_IFACE}" ]; then
		printf '%s\n' "$MR_LAN_IFACE"
	elif [ -d /sys/class/net/br0 ]; then
		printf 'br0\n'
	elif [ -d /sys/class/net/lan0 ]; then
		printf 'lan0\n'
	fi
}

check_conflicting_proxy() {
	if iptables -t nat -S PREROUTING 2>/dev/null | grep -Eq -- '-j (SHADOWSOCKS|V2RAY|CLASH)([ \t]|$)'; then
		echo_date "检测到其他透明代理插件正在占用 NAT PREROUTING 链，请先停用冲突插件（MerlinV2Ray 不会跨插件强停第三方服务）。"
		return 1
	fi
	if iptables -t nat -L PREROUTING -n 2>/dev/null | grep -Eq '^(SHADOWSOCKS|V2RAY|CLASH)[ \t]'; then
		echo_date "检测到其他透明代理插件正在占用 NAT PREROUTING 链，请先停用冲突插件（MerlinV2Ray 不会跨插件强停第三方服务）。"
		return 1
	fi
	return 0
}

setup_ipsets() {
	mode="$1"
	ipset create mr_whitelist hash:net -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_whitelist 失败。"; return 1; }
	if [ "${2:-}" != preserve ]; then
		ipset flush mr_whitelist >/dev/null 2>&1 || { echo_date "刷新 ipset mr_whitelist 失败。"; return 1; }
	fi
	if [ "${2:-}" != preserve ] || ! ipset save mr_whitelist 2>/dev/null | grep -q '^add mr_whitelist '; then
		server_host=""
		if mr_read_active_state allow_stale_gen; then
			server_host="$as_host"
		fi
		[ -n "$server_host" ] || server_host=$(mr_get mr_active_host)
		server_ip=$(resolve_host_ipv4 "$server_host")
		lan_ip=$(nvram get lan_ipaddr 2>/dev/null)

		for cidr in \
			0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 \
			169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 \
			224.0.0.0/4 240.0.0.0/4 223.5.5.5/32 119.29.29.29/32; do
			ipset add mr_whitelist "$cidr" -exist >/dev/null 2>&1 || { echo_date "写入 ipset 白名单网段 ${cidr} 失败。"; return 1; }
		done
		if [ -n "$lan_ip" ]; then
			ipset add mr_whitelist "${lan_ip}/24" -exist >/dev/null 2>&1 || return 1
		fi
		if [ -n "$server_ip" ]; then
			ipset add mr_whitelist "${server_ip}/32" -exist >/dev/null 2>&1 || return 1
		fi
	fi
	custom_wl=$(mr_get mr_custom_whitelist)
	if [ -n "$custom_wl" ]; then
		for ccidr in $(printf '%s' "$custom_wl" | tr ',;' '  '); do
			if printf '%s\n' "$ccidr" | awk '/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\/[0-9]+)?$/ {ok=1} END {exit(ok ? 0 : 1)}'; then
				ipset add mr_whitelist "$ccidr" -exist >/dev/null 2>&1 || true
			fi
		done
	fi

	ipset create mr_blacklist hash:ip -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_blacklist 失败。"; return 1; }
	ipset create mr_gfwlist hash:ip -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_gfwlist 失败。"; return 1; }

	if [ "$mode" = "chn" ]; then
		[ -s "$MR_RULES/chnroute.txt" ] || { echo_date "缺少大陆网段规则文件 chnroute.txt。"; return 1; }
		ipset create mr_chnroute hash:net -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_chnroute 失败。"; return 1; }
		if [ "${2:-}" != preserve ]; then
			ipset flush mr_chnroute >/dev/null 2>&1 || { echo_date "刷新 ipset mr_chnroute 失败。"; return 1; }
		fi
		awk '/^[0-9]/ {print "add mr_chnroute " $1 " -exist"}' "$MR_RULES/chnroute.txt" | ipset restore >/dev/null 2>&1 || {
			echo_date "批量导入 chnroute 网段失败。"
			return 1
		}
	fi
	return 0
}

start_chinadns_only() {
	sco_mode="$1"
	[ -z "$sco_mode" ] && sco_mode="gfw"
	[ -x "$MR_CDNS_BIN" ] || { echo_date "缺少私有 ChinaDNS-NG 可执行文件：${MR_CDNS_BIN}"; return 1; }
	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"

	wan_dns=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}')
	case "$wan_dns" in
		''|127.*|0.0.0.0) wan_dns="223.5.5.5" ;;
	esac

	cdns_to=$(mr_get mr_cdns_timeout)
	case "$cdns_to" in
		''|*[!0-9]*|0) cdns_to="" ;;
		*) [ "$cdns_to" -gt 60 ] 2>/dev/null && cdns_to="" ;;
	esac
	cdns_life=$(mr_get mr_cdns_tcp_life)
	case "$cdns_life" in
		''|*[!0-9]*|0) cdns_life="3" ;;
		*) [ "$cdns_life" -gt 60 ] 2>/dev/null && cdns_life="3" ;;
	esac
	set -- \
		-b 127.0.0.1 \
		-l "${MR_DNS_PORT}" \
		-c "${wan_dns},223.5.5.5" \
		-t "tcp://127.0.0.1#${MR_TRUST_DNS_PORT}?life=${cdns_life}"
	if [ -n "$cdns_to" ]; then
		set -- "$@" -o "$cdns_to"
	fi
	case "$sco_mode" in
		chn)
			( exec 8>&- 9>&- 2>/dev/null || true; MR_TX_LOCK_HELD="0"; exec "$MR_CDNS_BIN" "$@" \
				-g "$MR_RULES/gfwlist.txt" \
				-4 mr_chnroute \
				-N >/dev/null 2>&1 ) &
			;;
		global)
			( exec 8>&- 9>&- 2>/dev/null || true; MR_TX_LOCK_HELD="0"; exec "$MR_CDNS_BIN" "$@" \
				-g "$MR_RULES/gfwlist.txt" \
				-d gfw \
				-N >/dev/null 2>&1 ) &
			;;
		*)
			( exec 8>&- 9>&- 2>/dev/null || true; MR_TX_LOCK_HELD="0"; exec "$MR_CDNS_BIN" "$@" \
				-g "$MR_RULES/gfwlist.txt" \
				-d chn \
				-N >/dev/null 2>&1 ) &
			;;
	esac
	cpid=$!
	printf '%s\n' "$cpid" >"$MR_CDNS_PIDFILE"
	return 0
}

start_processes() {
	mode="$1"
	[ -z "$mode" ] && mode="gfw"
	[ -x "$MR_XRAY_BIN" ] || { echo_date "缺少私有 Xray 可执行文件：${MR_XRAY_BIN}"; return 1; }
	[ -x "$MR_CDNS_BIN" ] || { echo_date "缺少私有 ChinaDNS-NG 可执行文件：${MR_CDNS_BIN}"; return 1; }

	if ! mr_verify_xray_schema "$MR_XRAY_JSON"; then
		echo_date "Xray 配置文件缺少 7914 DNS 隧道或必要入站定义，已中止启动。"
		return 1
	fi
	if ! "$MR_XRAY_BIN" run -test -c "$MR_XRAY_JSON" >/dev/null 2>&1; then
		echo_date "Xray 运行配置预检未通过，拒绝切换进程。"
		return 1
	fi

	cfg_hash=$(mr_sha256 "$MR_XRAY_JSON") || { echo_date "计算 xray.json SHA-256 失败。"; return 1; }
	cfg_ob_norm=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON") || { echo_date "提取 xray.json 代理出站指纹失败。"; return 1; }
	cfg_fp=$(mr_str_sha256 "$cfg_ob_norm") || return 1

	live_name=""
	live_gen=""
	if mr_read_active_state; then
		live_name="$as_name"
		live_gen="$as_gen"
		if [ "$as_fp" != "$cfg_fp" ]; then
			echo_date "原子活动节点指纹与磁盘 xray.json 不一致，拒绝启动未确认配置。"
			return 1
		fi
	else
		live_name=$(mr_get mr_active_name)
		live_gen=$(mr_next_active_gen)
	fi
	live_label=$(mr_str_sha256 "$live_name") || return 1

	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
	rm -f "$MR_LIVE_STATE"
	mr_del mr_loaded_cfg_hash

	( exec 8>&- 9>&- 2>/dev/null || true; MR_TX_LOCK_HELD="0"; exec "$MR_XRAY_BIN" run -c "$MR_XRAY_JSON" >/dev/null 2>&1 ) &
	xpid=$!
	printf '%s\n' "$xpid" >"$MR_XRAY_PIDFILE"

	start_chinadns_only "$mode" || {
		mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
		return 1
	}

	sleep "${MR_START_SETTLE_SEC:-1}" 2>/dev/null || sleep 1

	tries=0
	ports_ready="0"
	while [ "$tries" -lt 5 ]; do
		live_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
		live_cpid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
		if [ -z "$live_xpid" ]; then
			wait "$xpid" >/dev/null 2>&1 || true
			mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
			rm -f "$MR_XRAY_PIDFILE"
			echo_date "Xray 核心进程启动失败或异常退出！"
			return 1
		fi
		if [ -z "$live_cpid" ]; then
			wait "$cpid" >/dev/null 2>&1 || true
			mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
			rm -f "$MR_CDNS_PIDFILE"
			echo_date "ChinaDNS-NG 防污染 DNS 进程启动失败或参数错误，已中止切换以保护原厂 DNS！"
			return 1
		fi
		if mr_runtime_ports_ok; then
			ports_ready="1"
			break
		fi
		tries=$((tries + 1))
		[ "$tries" -lt 5 ] && sleep 1
	done

	if [ "$ports_ready" != "1" ]; then
		mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
		mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
		echo_date "双进程未在预期时间内完成本地端口监听（3333 / 23456 / 7914 / 7913），已中止切换！"
		return 1
	fi

	if ! mr_write_live_state "$live_xpid" "$cfg_hash" "$cfg_fp" "$live_label" "$mode" "$live_gen"; then
		mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
		mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
		rm -f "$MR_LIVE_STATE"
		echo_date "写入进程原子运行身份记录失败，已中止启动以防止运行身份失控！"
		return 1
	fi
	mr_set mr_loaded_cfg_hash "$cfg_hash"
	echo_date "双核心启动并通过端口与原子运行记录校验（Xray PID: ${live_xpid}, ChinaDNS-NG PID: ${live_cpid}, Gen: ${live_gen}）。"
	return 0
}

setup_dnsmasq() {
	mode="$1"
	mkdir -p /jffs/configs/dnsmasq.d || { echo_date "创建 dnsmasq.d 目录失败。"; return 1; }
	conf="/jffs/configs/dnsmasq.d/merlinray.conf"
	tmp_conf="/jffs/configs/dnsmasq.d/.merlinray.conf.$$"
	if [ "$mode" = "gfw" ] && [ -s "$MR_RULES/gfwlist.txt" ]; then
		awk -v port="$MR_DNS_PORT" '
			/^[a-zA-Z0-9.-]+$/ {
				printf "server=/%s/127.0.0.1#%s\nipset=/%s/mr_gfwlist\n", $1, port, $1
			}
		' "$MR_RULES/gfwlist.txt" >"$tmp_conf" || { rm -f "$tmp_conf"; return 1; }
	else
		cat >"$tmp_conf" <<EOF || { rm -f "$tmp_conf"; return 1; }
no-resolv
server=127.0.0.1#${MR_DNS_PORT}
EOF
	fi
	[ -s "$tmp_conf" ] || { rm -f "$tmp_conf"; echo_date "生成 dnsmasq 分流配置失败。"; return 1; }

	mkdir -p /jffs/scripts || { rm -f "$tmp_conf"; return 1; }
	if [ ! -f /jffs/scripts/dnsmasq.postconf ]; then
		printf '#!/bin/sh\n' >/jffs/scripts/dnsmasq.postconf || { rm -f "$tmp_conf"; return 1; }
	fi
	hook_present="0"
	grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null && hook_present="1"
	same_conf="0"
	if [ -s "$conf" ] && cmp -s "$tmp_conf" "$conf" 2>/dev/null; then
		same_conf="1"
	fi

	mv -f "$tmp_conf" "$conf" || { rm -f "$tmp_conf"; return 1; }
	sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
	printf 'if [ -f /jffs/configs/dnsmasq.d/merlinray.conf ] && ! grep -q "conf-dir=/jffs/configs/dnsmasq.d" "$1" 2>/dev/null; then echo "conf-file=/jffs/configs/dnsmasq.d/merlinray.conf" >>"$1"; fi # MERLINRAY_HOOK\n' >>/jffs/scripts/dnsmasq.postconf || return 1
	chmod 0755 /jffs/scripts/dnsmasq.postconf || return 1

	if [ "${2:-}" = "if_needed" ] && [ "$same_conf" = "1" ] && [ "$hook_present" = "1" ]; then
		mr_detect_dns_frontend
		if [ "$MR_FRONT_OWNER" = "custom" ] || [ "$MR_FRONT_PORT" = "0" ]; then
			return 0
		fi
		if [ "$MR_FRONT_OWNER" = "plugin" ] && [ "$(mr_probe_dns_frontend "proxy" | tr -d '\r\n ')" = "1" ]; then
			return 0
		fi
	fi

	if ! service restart_dnsmasq >/dev/null 2>&1; then
		rm -f "$conf"
		sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
		echo_date "重启 dnsmasq 应用分流规则失败，已撤销临时 DNS 配置。"
		return 1
	fi
	if mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
		mr_detect_dns_frontend
		if [ "$MR_FRONT_PORT" != "0" ] && ! mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
			sleep 0.2 2>/dev/null || sleep 1
			if ! mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
				rm -f "$conf"
				sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
				echo_date "重启 dnsmasq 后前端端口 ${MR_FRONT_PORT} 未进入监听，已撤销临时 DNS 配置。"
				return 1
			fi
		fi
	fi
	return 0
}

mr_add_fwd_block_rule() {
	af_proto="$1"
	shift
	if [ "$af_proto" = "tcp" ]; then
		iptables -t filter -A MERLINRAY_FWD -p tcp "$@" -j REJECT --reject-with tcp-reset >/dev/null 2>&1 && return 0
	fi
	iptables -t filter -A MERLINRAY_FWD -p "$af_proto" "$@" -j REJECT >/dev/null 2>&1 && return 0
	iptables -t filter -A MERLINRAY_FWD -p "$af_proto" "$@" -j DROP >/dev/null 2>&1 || true
}

flush_iptables() {
	while iptables -t nat -D PREROUTING -p tcp -j MERLINRAY >/dev/null 2>&1; do :; done
	for lif in br0 lan0 "${MR_LAN_IFACE:-}"; do
		[ -n "$lif" ] || continue
		while iptables -t nat -D PREROUTING -i "$lif" -p udp --dport 53 -j MR_LAN_DNS >/dev/null 2>&1; do :; done
		while iptables -t filter -D FORWARD -i "$lif" -j MERLINRAY_FWD >/dev/null 2>&1; do :; done
	done
	iptables -t nat -F MR_LAN_DNS >/dev/null 2>&1 || true
	iptables -t nat -X MR_LAN_DNS >/dev/null 2>&1 || true
	iptables -t nat -F MERLINRAY >/dev/null 2>&1 || true
	iptables -t nat -X MERLINRAY >/dev/null 2>&1 || true
	iptables -t filter -F MERLINRAY_FWD >/dev/null 2>&1 || true
	iptables -t filter -X MERLINRAY_FWD >/dev/null 2>&1 || true
}

apply_iptables() {
	mode="$1"
	case "$mode" in gfw|chn|global) ;; *) mode=gfw ;; esac
	if [ "${2:-}" != prepared ]; then
		setup_ipsets "$mode" preserve || return 1
	fi
	flush_iptables

	lan_if=$(mr_detect_lan_iface)
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null | awk '{print $1}' || true)
	dns_hijack="0"
	dns_port="53"
	if [ -n "$lan_if" ]; then
		mr_detect_dns_frontend
		dns_port="$MR_FRONT_PORT"
		if [ "$MR_FRONT_OWNER" != "custom" ] && [ "$dns_port" != "0" ] && [ -n "$lan_ip" ] && mr_udp_host_port_listening "$lan_ip" "$dns_port"; then
			dns_hijack="1"
		fi
	fi

	iptables -t nat -N MERLINRAY >/dev/null 2>&1 || { echo_date "创建 NAT 链 MERLINRAY 失败。"; return 1; }
	# P2-1: Redirect LAN client hardcoded TCP/53 DNS queries to local router dnsmasq before whitelist exemptions
	if [ "$dns_hijack" = "1" ]; then
		iptables -t nat -A MERLINRAY -i "$lan_if" -p tcp --dport 53 -j REDIRECT --to-ports "$dns_port" >/dev/null 2>&1 || true
	fi
	iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_whitelist dst -j RETURN || { flush_iptables; return 1; }
	case "$mode" in
		gfw)
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_blacklist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}" || { flush_iptables; return 1; }
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_gfwlist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}" || { flush_iptables; return 1; }
			;;
		chn)
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_blacklist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}" || { flush_iptables; return 1; }
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_chnroute dst -j RETURN || { flush_iptables; return 1; }
			iptables -t nat -A MERLINRAY -p tcp -j REDIRECT --to-ports "${MR_REDIR_PORT}" || { flush_iptables; return 1; }
			;;
		global)
			iptables -t nat -A MERLINRAY -p tcp -j REDIRECT --to-ports "${MR_REDIR_PORT}" || { flush_iptables; return 1; }
			;;
	esac
	iptables -t nat -A PREROUTING -p tcp -j MERLINRAY || {
		flush_iptables
		echo_date "挂载 NAT PREROUTING 规则失败。"
		return 1
	}

	# P2-1: Redirect LAN client hardcoded UDP/53 DNS queries via MR_LAN_DNS (keeps PREROUTING -j MERLINRAY count == 1 for I4)
	if [ "$dns_hijack" = "1" ]; then
		if iptables -t nat -N MR_LAN_DNS >/dev/null 2>&1; then
			if iptables -t nat -A MR_LAN_DNS -p udp --dport 53 -j REDIRECT --to-ports "$dns_port" >/dev/null 2>&1; then
				iptables -t nat -I PREROUTING 1 -i "$lan_if" -p udp --dport 53 -j MR_LAN_DNS >/dev/null 2>&1 || {
					iptables -t nat -F MR_LAN_DNS >/dev/null 2>&1 || true
					iptables -t nat -X MR_LAN_DNS >/dev/null 2>&1 || true
				}
			else
				iptables -t nat -X MR_LAN_DNS >/dev/null 2>&1 || true
			fi
		fi
	fi

	# P2-1 / A4 (DoT 853 guard with mr_whitelist exemptions) & P2-2 (QUIC udp/443 -> proxied TCP/443 fallback) on forwarded LAN->WAN traffic
	if [ -n "$lan_if" ] && iptables -t filter -N MERLINRAY_FWD >/dev/null 2>&1; then
		if [ "$MR_FRONT_OWNER" != "custom" ] && [ "$dns_port" != "0" ]; then
			iptables -t filter -A MERLINRAY_FWD -p tcp --dport 853 -m set --match-set mr_whitelist dst -j RETURN >/dev/null 2>&1 || true
			mr_add_fwd_block_rule tcp --dport 853
			iptables -t filter -A MERLINRAY_FWD -p udp --dport 853 -m set --match-set mr_whitelist dst -j RETURN >/dev/null 2>&1 || true
			mr_add_fwd_block_rule udp --dport 853
		fi
		iptables -t filter -A MERLINRAY_FWD -p udp --dport 443 -m set --match-set mr_whitelist dst -j RETURN >/dev/null 2>&1 || true
		case "$mode" in
			gfw)
				mr_add_fwd_block_rule udp --dport 443 -m set --match-set mr_blacklist dst
				mr_add_fwd_block_rule udp --dport 443 -m set --match-set mr_gfwlist dst
				;;
			chn)
				mr_add_fwd_block_rule udp --dport 443 -m set --match-set mr_blacklist dst
				iptables -t filter -A MERLINRAY_FWD -p udp --dport 443 -m set --match-set mr_chnroute dst -j RETURN >/dev/null 2>&1 || true
				mr_add_fwd_block_rule udp --dport 443
				;;
			global)
				mr_add_fwd_block_rule udp --dport 443
				;;
		esac
		iptables -t filter -I FORWARD 1 -i "$lan_if" -j MERLINRAY_FWD >/dev/null 2>&1 || {
			iptables -t filter -F MERLINRAY_FWD >/dev/null 2>&1 || true
			iptables -t filter -X MERLINRAY_FWD >/dev/null 2>&1 || true
		}
	fi
	return 0
}

ensure_maintenance_hooks() {
	mkdir -p /jffs/scripts /koolshare/init.d
	for hook in /jffs/scripts/wan-start /jffs/scripts/nat-start; do
		[ -f "$hook" ] || printf '#!/bin/sh\n' >"$hook"
		sed -i '/MERLINRAY_HOOK/d' "$hook" 2>/dev/null
		printf '/bin/sh /koolshare/scripts/mr_config.sh nat >/dev/null 2>&1 & # MERLINRAY_HOOK\n' >>"$hook"
		chmod 0755 "$hook"
	done
	ln -sf /koolshare/scripts/mr_config.sh /koolshare/init.d/S99merlinray.sh 2>/dev/null || true
	if type cru >/dev/null 2>&1; then
		cru a mr_watchdog "*/2 * * * * /bin/sh /koolshare/scripts/mr_config.sh watchdog" >/dev/null 2>&1 || true
		if [ "$(mr_get mr_auto_sync)" = "1" ]; then
			cru a mr_sub_sync "15 */6 * * * /bin/sh /koolshare/scripts/mr_sub.sh cron" >/dev/null 2>&1 || true
		else
			cru d mr_sub_sync >/dev/null 2>&1 || true
		fi
	fi
}

remove_all_hooks() {
	for hook in /jffs/scripts/wan-start /jffs/scripts/nat-start /jffs/scripts/dnsmasq.postconf; do
		if [ -f "$hook" ]; then
			sed -i '/MERLINRAY_HOOK/d' "$hook" 2>/dev/null
		fi
	done
	rm -f /jffs/configs/dnsmasq.d/merlinray.conf /koolshare/init.d/S99merlinray.sh
	if type cru >/dev/null 2>&1; then
		cru d mr_sub_sync >/dev/null 2>&1 || true
		cru d mr_watchdog >/dev/null 2>&1 || true
	fi
}

mr_reset_reload_backoff() {
	rm -f "$MR_RELOAD_BACKOFF_FILE" >/dev/null 2>&1 || true
}

# P2-3: Only restart dnsmasq during failed reload teardown if plugin DNS takeover was actually present
# (or on explicit stop / prior failed restore), eliminating 2-minute DNS thrashing on persistent daemon crashes.
teardown_dataplane() {
	td_dns_policy="${1:-force}"
	TEARDOWN_DNS_OK="0"
	had_dns_takeover="0"
	if [ -f /jffs/configs/dnsmasq.d/merlinray.conf ] || grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null || [ "$(mr_get mr_dns_restore_failed)" = "1" ]; then
		had_dns_takeover="1"
	else
		for _acf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf; do
			if [ -r "$_acf" ] && grep -Eq '(merlinray\.conf|127\.0\.0\.1#7913)' "$_acf" 2>/dev/null; then
				had_dns_takeover="1"
				break
			fi
		done
	fi
	flush_iptables
	if [ -f /jffs/scripts/dnsmasq.postconf ]; then
		sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
	fi
	rm -f /jffs/configs/dnsmasq.d/merlinray.conf
	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
	rm -f "$MR_LIVE_STATE"
	mr_del mr_loaded_cfg_hash
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	for setname in mr_whitelist mr_blacklist mr_gfwlist mr_chnroute; do
		ipset destroy "$setname" >/dev/null 2>&1 || true
	done
	if [ "$td_dns_policy" = "if_taken_over" ] && [ "$had_dns_takeover" = "0" ]; then
		TEARDOWN_DNS_OK="1"
		MR_DNS_RESTORE_RESULT="already_direct"
		return 0
	fi
	if mr_restart_and_verify_dnsmasq 3 restore; then
		TEARDOWN_DNS_OK="1"
	else
		TEARDOWN_DNS_OK="0"
	fi
}

prepare_identity() {
	preflight_rc=0
	/bin/sh /koolshare/scripts/mr_sub.sh migrate_schema || preflight_rc=$?
	unset MR_COMMITTED_TARGET
	if [ "$preflight_rc" != 0 ] && { mr_runtime_procs_alive || [ -n "$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)" ]; }; then
		echo_date "节点预检未通过，已保留正在工作的代理与网络规则。"
		return 1
	fi
	return 0
}

do_start() {
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw"; mr_set mr_mode "gfw" ;; esac
	echo_date "正在启动 MerlinV2Ray 透明代理（模式：${mode}）..."
	prepare_identity || return 1
	if ! check_conflicting_proxy; then
		mr_runtime_procs_alive || mr_set mr_enable "0"
		return 1
	fi
	if [ "$preflight_rc" != 0 ] || ! setup_ipsets "$mode" || ! start_processes "$mode" || ! setup_dnsmasq "$mode" || ! apply_iptables "$mode" prepared; then
		teardown_dataplane if_taken_over
		remove_all_hooks
		mr_set mr_enable "0"
		if [ "$TEARDOWN_DNS_OK" = "1" ]; then
			echo_date "启动失败，已完整回滚网络规则并保持原厂直连 DNS。"
		else
			echo_date "启动失败，已清理插件转发与接管规则，但 dnsmasq 重启或直连 DNS 恢复未通过，请检查路由器 DNS 服务！"
		fi
		return 1
	fi
	mr_del mr_dns_restore_failed
	mr_del mr_wd_front_cooldown
	mr_reset_reload_backoff
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	mr_set mr_enable "1"
	ensure_maintenance_hooks
	echo_date "MerlinV2Ray 透明代理已启用并挂载防火墙与巡检自愈钩子。"
	return 0
}

# I1 Process Conservation on Panel Save & Apply:
# When mr_enable=1 and live Xray is already healthy on the confirmed node:
# - If routing mode is unchanged, update hooks, ipset exemptions, and NAT rules WITHOUT restarting Xray, ChinaDNS-NG, or healthy dnsmasq.
# - Even if routing mode changed (gfw <-> chn <-> global), keep live Xray PID & TCP connections intact while updating ChinaDNS-NG, dnsmasq, and iptables!
do_apply_rpc() {
	rm -f /tmp/.merlinray_leg_src_mig >/dev/null 2>&1 || true
	[ -n "$(mr_get mr_sub_url)" ] && mr_del mr_sub_url
	[ -n "$(mr_get mr_manual_uris)" ] && mr_del mr_manual_uris
	do_apply
}

do_apply() {
	if [ -z "$(mr_get mr_sources)" ] && { [ -n "$(mr_get mr_sub_url)" ] || [ -n "$(mr_get mr_manual_uris)" ]; }; then
		/bin/sh /koolshare/scripts/mr_sub.sh migrate_sources >/dev/null 2>&1 || true
	fi
	if [ "$(mr_get mr_enable)" != "1" ]; then
		do_stop
		return $?
	fi
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw"; mr_set mr_mode "gfw" ;; esac
	if ! mr_runtime_procs_alive; then
		do_start
		return $?
	fi
	# Live daemons exist: if pending reselect or unconfirmed identity, update non-destructive cron hooks and preserve live tunnel
	if mr_is_reselect_required; then
		ensure_maintenance_hooks
		echo_date "当前处于待重新选择节点状态，已保留现有代理连接不断流，请从节点列表点击选择指定新节点。"
		return 1
	fi
	prepare_identity || return 1
	[ "$preflight_rc" = "0" ] || return 1
	check_conflicting_proxy || return 1

	ap_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	if [ -n "$ap_xpid" ] && mr_check_runtime_health && mr_read_live_state "$ap_xpid"; then
		if [ "$ls_mode" = "$mode" ]; then
			setup_ipsets "$mode" preserve || return 1
			setup_dnsmasq "$mode" if_needed || return 1
			apply_iptables "$mode" prepared || return 1
			mr_reset_reload_backoff
			ensure_maintenance_hooks
			echo_date "配置与运行中连接一致（模式：${mode}），已无损同步防火墙与定时任务，未中断现有 TCP 连接。"
			return 0
		fi
		# Routing mode changed while active Xray outbound config is identical: preserve Xray PID, switch only ChinaDNS-NG + dnsmasq + NAT
		echo_date "正在无损切换分流模式（${ls_mode} -> ${mode}），保持 Xray 现有连接不断流..."
		if setup_ipsets "$mode" && start_chinadns_only "$mode"; then
			sleep 0.4 2>/dev/null || sleep 1
			ap_cpid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
			if [ -n "$ap_cpid" ] && mr_runtime_ports_ok &&
			   [ "$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN")" = "$ap_xpid" ] &&
			   mr_write_live_state "$ap_xpid" "$ls_cfg" "$ls_fp" "$ls_label" "$mode" "$ls_gen" &&
			   setup_dnsmasq "$mode" && apply_iptables "$mode" prepared; then
				mr_reset_reload_backoff
				ensure_maintenance_hooks
				echo_date "分流模式已无损切换至 ${mode}（Xray PID ${ap_xpid} 保持不变）。"
				return 0
			fi
		fi
	fi
	do_reload
}

do_stop() {
	keep="$1"
	if [ "$keep" != "keep_flag" ]; then
		mr_set mr_enable "0"
	fi
	echo_date "正在停止 MerlinV2Ray 并清理转发与 DNS 规则..."
	teardown_dataplane force
	mr_reset_reload_backoff
	if [ "$keep" = "keep_flag" ]; then
		ensure_maintenance_hooks
	else
		remove_all_hooks
		mr_set mr_enable "0"
	fi
	if [ "$TEARDOWN_DNS_OK" != "1" ]; then
		echo_date "MerlinV2Ray 数据面已停用并清理接管配置，但 dnsmasq 重启或直连 DNS 恢复失败，请检查路由器 DNS 服务！"
		return 1
	fi
	mr_del mr_wd_front_cooldown
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	if [ "${MR_DNS_RESTORE_RESULT:-restored}" = "custom_preserved" ]; then
		echo_date "MerlinV2Ray 数据面已停用，检测到第三方自定义 DNS 服务在线，已退让保留现有端口绑定。"
	elif [ "${MR_DNS_RESTORE_RESULT:-restored}" = "unverified" ]; then
		echo_date "MerlinV2Ray 数据面已停用，已完成 dnsmasq 重启与端口监听核验。"
	else
		echo_date "MerlinV2Ray 数据面已停用，局域网已恢复原厂直连 DNS。"
	fi
	return 0
}

do_reload() {
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw" ;; esac
	prepare_identity || return 1
	if [ "$preflight_rc" != 0 ] || ! check_conflicting_proxy || ! setup_ipsets "$mode" || ! start_processes "$mode" || ! setup_dnsmasq "$mode" || ! apply_iptables "$mode" prepared; then
		teardown_dataplane if_taken_over
		if [ "$(mr_get mr_enable)" = "1" ]; then
			ensure_maintenance_hooks
		fi
		if [ "$TEARDOWN_DNS_OK" = "1" ]; then
			echo_date "热重载未通过，已确保撤下转发与 no-resolv 保持直连 DNS，并保留定时同步与巡检任务供后续自愈重试。"
		else
			echo_date "热重载未通过，已撤下插件转发与 no-resolv 配置，但 dnsmasq 重启或直连 DNS 恢复未通过！"
		fi
		return 1
	fi
	mr_del mr_dns_restore_failed
	mr_del mr_wd_front_cooldown
	mr_reset_reload_backoff
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	if [ "$(mr_get mr_enable)" = "1" ]; then
		ensure_maintenance_hooks
	fi
	echo_date "MerlinV2Ray 热重载完成。"
	return 0
}

do_repair_dns() {
	[ "$(mr_get mr_enable)" = "1" ] && mr_runtime_procs_alive || return 1
	rd_mode=$(mr_get mr_mode)
	case "$rd_mode" in gfw|chn|global) ;; *) rd_mode="gfw" ;; esac
	setup_dnsmasq "$rd_mode"
}

mr_write_wd_front_state() {
	wws_cnt="$1"
	wws_ts="$2"
	wws_tc="/tmp/.merlinray_front_wd_tries.$$"
	wws_tt="/tmp/.merlinray_front_wd_ts.$$"
	printf '%s\n' "$wws_cnt" >"$wws_tc" && mv -f "$wws_tc" /tmp/merlinray_front_wd_tries || rm -f "$wws_tc"
	if [ -n "$wws_ts" ] && [ "$wws_ts" -gt 0 ] 2>/dev/null; then
		printf '%s\n' "$wws_ts" >"$wws_tt" && mv -f "$wws_tt" /tmp/merlinray_front_wd_ts || rm -f "$wws_tt"
	fi
}

reconcile_background() {
	if mr_runtime_procs_alive; then
		if mr_is_reselect_required; then
			return 2
		fi
		wd_rl=0
		/bin/sh /koolshare/scripts/mr_sub.sh reconcile_live || wd_rl=$?
		if [ "$wd_rl" = "2" ] && mr_runtime_procs_alive; then
			echo_date "后台巡检检测到运行中连接缺少确认记录或与本地节点表冲突，已保持现有代理进程不重启。"
			return 2
		fi
	fi
	return 0
}

watchdog_frontend() {
	if mr_is_elf "$MR_XRAY_BIN" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		mr_detect_dns_frontend
		if [ "$MR_FRONT_OWNER" = "custom" ]; then
			return 0
		fi
		fp_state=$(mr_probe_dns_frontend "proxy" | tr -d '\r\n ')
		if [ "$fp_state" = "1" ] || [ "$fp_state" = "unverified" ]; then
			rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
			mr_del mr_wd_front_cooldown
			mr_del mr_dns_restore_failed
			return 0
		fi
		if [ "$MR_FRONT_OWNER" != "plugin" ]; then
			echo_date "Watchdog 检测到本地 DNS 入口（${MR_FRONT_HOST}:${MR_FRONT_PORT}）未响应，但未确认本插件接管标记，跳过自动重启。"
			return 1
		fi
		wd_cnt=0
		if [ -f /tmp/merlinray_front_wd_tries ]; then
			wd_cnt=$(sed -n '1p' /tmp/merlinray_front_wd_tries 2>/dev/null | tr -d '\r\n ')
			case "$wd_cnt" in ''|*[!0-9]*) wd_cnt=0 ;; esac
		fi
		now_ts=$(mr_now_epoch)
		if [ "$wd_cnt" -ge 3 ]; then
			cd_sec="${MR_WD_COOLDOWN_SEC:-1800}"
			case "$cd_sec" in ''|*[!0-9]*) cd_sec=1800 ;; esac
			last_ts=0
			if [ -f /tmp/merlinray_front_wd_ts ]; then
				last_ts=$(sed -n '1p' /tmp/merlinray_front_wd_ts 2>/dev/null | tr -d '\r\n ')
				case "$last_ts" in ''|*[!0-9]*) last_ts=0 ;; esac
			fi
			if [ "$last_ts" -le 0 ] || [ "$now_ts" -lt "$last_ts" ]; then
				mr_write_wd_front_state "$wd_cnt" "$now_ts"
				mr_set mr_wd_front_cooldown "1"
				echo_date "Watchdog 前端 dnsmasq 自愈已达连续 3 次服务调用上限，已补齐冷却起始时间戳并进入 ${cd_sec}s 冷却保护窗口。"
				return 1
			fi
			if [ "$now_ts" -lt $((last_ts + cd_sec)) ]; then
				mr_set mr_wd_front_cooldown "1"
				echo_date "Watchdog 前端 dnsmasq 自愈已达连续 3 次服务调用上限，处于 ${cd_sec}s 冷却保护窗口，暂停重复重启。"
				return 1
			fi
			mr_write_wd_front_state "$wd_cnt" "$now_ts"
			echo_date "Watchdog 前端 dnsmasq 冷却保护窗口（${cd_sec}s）已满，执行单次受控恢复试探..."
			if mr_restart_and_verify_dnsmasq 1 watchdog; then
				rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
				mr_del mr_wd_front_cooldown
				mr_del mr_dns_restore_failed
				echo_date "Watchdog 冷却试探已恢复前端 dnsmasq 并核验本地 DNS 入口正常。"
				return 0
			fi
			mr_set mr_wd_front_cooldown "1"
			echo_date "Watchdog 冷却试探后前端 dnsmasq 仍未恢复，重新进入 ${cd_sec}s 冷却保护窗口！"
			return 1
		fi
		wd_cnt=$((wd_cnt + 1))
		mr_write_wd_front_state "$wd_cnt" "$now_ts"
		echo_date "Watchdog 检测到前端 dnsmasq（${MR_FRONT_HOST}:${MR_FRONT_PORT}）停止响应，正在执行受限恢复（第 ${wd_cnt}/3 次调用）..."
		if mr_restart_and_verify_dnsmasq 1 watchdog; then
			rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
			mr_del mr_wd_front_cooldown
			mr_del mr_dns_restore_failed
			echo_date "Watchdog 已恢复前端 dnsmasq 并核验本地 DNS 入口正常。"
			return 0
		fi
		[ "$wd_cnt" -ge 3 ] && mr_set mr_wd_front_cooldown "1"
		echo_date "Watchdog 重启前端 dnsmasq 后本地 DNS 入口仍未恢复！"
		return 1
	fi
	return 0
}

# P2-3: Exponential reload backoff up to 30m (1800s) on persistent daemon/reload failures.
mr_check_reload_backoff() {
	[ -f "$MR_RELOAD_BACKOFF_FILE" ] || return 0
	rb_cnt=""
	rb_ts=""
	read -r rb_cnt rb_ts <"$MR_RELOAD_BACKOFF_FILE" 2>/dev/null || return 0
	case "$rb_cnt" in ''|*[!0-9]*|0) return 0 ;; esac
	case "$rb_ts" in ''|*[!0-9]*|0) return 0 ;; esac
	rb_min_cnt=2
	[ "${MR_WD_RELOAD_IMMEDIATE_BACKOFF:-0}" = "1" ] && rb_min_cnt=1
	[ "$rb_cnt" -ge "$rb_min_cnt" ] 2>/dev/null || return 0

	rb_base="${MR_WD_RELOAD_BASE_SEC:-120}"
	rb_max="${MR_WD_RELOAD_MAX_SEC:-1800}"
	case "$rb_base" in ''|*[!0-9]*|0) rb_base=120 ;; esac
	case "$rb_max" in ''|*[!0-9]*|0) rb_max=1800 ;; esac

	rb_wait="$rb_base"
	rb_step=1
	while [ "$rb_step" -lt "$rb_cnt" ]; do
		rb_wait=$((rb_wait * 2))
		if [ "$rb_wait" -ge "$rb_max" ]; then
			rb_wait="$rb_max"
			break
		fi
		rb_step=$((rb_step + 1))
	done
	[ "$rb_wait" -gt "$rb_max" ] && rb_wait="$rb_max"

	rb_now=$(mr_now_epoch)
	if [ "$rb_now" -ge "$rb_ts" ] && [ "$rb_now" -lt $((rb_ts + rb_wait)) ]; then
		echo_date "Watchdog 自愈重载处于指数退避保护窗口（已连续失败 ${rb_cnt} 次，退避 ${rb_wait}s，剩余 $((rb_ts + rb_wait - rb_now))s），跳过本次重载以避免频繁抖动。"
		return 1
	fi
	return 0
}

mr_record_reload_failure() {
	rf_cnt=0
	if [ -f "$MR_RELOAD_BACKOFF_FILE" ]; then
		read -r rf_cnt _rf_old_ts <"$MR_RELOAD_BACKOFF_FILE" 2>/dev/null || rf_cnt=0
		case "$rf_cnt" in ''|*[!0-9]*) rf_cnt=0 ;; esac
	fi
	rf_cnt=$((rf_cnt + 1))
	rf_now=$(mr_now_epoch)
	rf_tmp="${MR_RELOAD_BACKOFF_FILE}.$$"
	printf '%s %s\n' "$rf_cnt" "$rf_now" >"$rf_tmp" 2>/dev/null && mv -f "$rf_tmp" "$MR_RELOAD_BACKOFF_FILE" 2>/dev/null || rm -f "$rf_tmp" >/dev/null 2>&1 || true
}

do_watchdog() {
	[ "$(mr_get mr_enable)" = "1" ] || return 0
	bg_rc=0
	reconcile_background || bg_rc=$?
	if [ "$bg_rc" = 2 ] || mr_check_runtime_health; then
		[ "$bg_rc" = 0 ] && mr_reset_reload_backoff
		watchdog_frontend || return 1
		[ "$bg_rc" = 0 ] || return 1
		return 0
	fi
	mr_check_reload_backoff || return 1
	echo_date "Watchdog 检测到核心守护进程退出或端口未就绪，正在尝试自愈重载..."
	if do_reload; then
		echo_date "Watchdog 自愈重载成功。"
		return 0
	fi
	mr_record_reload_failure
	return 1
}

do_restart_tx() {
	mr_runtime_procs_alive || teardown_dataplane if_taken_over
	do_start
}

do_nat() {
	[ "$(mr_get mr_enable)" = "1" ] || return 0
	bg_rc=0
	reconcile_background || bg_rc=$?
	if [ "$bg_rc" = 2 ] || mr_check_runtime_health; then
		nat_mode=$(mr_get mr_mode)
		nat_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
		if [ -n "$nat_xpid" ] && mr_read_live_state "$nat_xpid"; then
			nat_mode="$ls_mode"
		fi
		apply_iptables "$nat_mode" || return 1
		[ "$bg_rc" = 0 ]
	else
		do_reload
	fi
}

case "$1" in
	start) mr_with_tx_lock do_start ;;
	apply) mr_with_tx_lock do_apply ;;
	stop) mr_with_tx_lock do_stop ;;
	stop_keep_flag) mr_with_tx_lock do_stop "keep_flag" ;;
	restart) mr_with_tx_lock do_restart_tx ;;
	reload) mr_with_tx_lock do_reload ;;
	repair_dns) mr_with_tx_lock do_repair_dns ;;
	watchdog)
		[ "$(mr_get mr_enable)" = "1" ] || exit 0
		mr_with_tx_lock do_watchdog
		;;
	nat)
		[ "$(mr_get mr_enable)" = "1" ] || exit 0
		mr_with_tx_lock do_nat
		;;
	*)
		case "$2" in
			apply) mr_rpc_run "$1" mr_with_tx_lock do_apply_rpc ;;
			restart) mr_rpc_run "$1" mr_with_tx_lock do_reload ;;
			stop) mr_rpc_run "$1" mr_with_tx_lock do_stop ;;
		esac
		;;
esac
