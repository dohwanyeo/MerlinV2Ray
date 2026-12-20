#!/bin/sh
# MerlinV2Ray transparent proxy controller (iptables NAT + ipset + chinadns-ng TCP tunnel + watchdog)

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
	server_host=$(mr_get mr_active_host)
	server_ip=$(resolve_host_ipv4 "$server_host")
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null)

	ipset create mr_whitelist hash:net -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_whitelist 失败。"; return 1; }
	ipset flush mr_whitelist >/dev/null 2>&1 || { echo_date "刷新 ipset mr_whitelist 失败。"; return 1; }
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

	ipset create mr_blacklist hash:ip -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_blacklist 失败。"; return 1; }
	ipset create mr_gfwlist hash:ip -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_gfwlist 失败。"; return 1; }

	if [ "$mode" = "chn" ]; then
		[ -s "$MR_RULES/chnroute.txt" ] || { echo_date "缺少大陆网段规则文件 chnroute.txt。"; return 1; }
		ipset create mr_chnroute hash:net -exist >/dev/null 2>&1 || { echo_date "创建 ipset mr_chnroute 失败。"; return 1; }
		ipset flush mr_chnroute >/dev/null 2>&1 || { echo_date "刷新 ipset mr_chnroute 失败。"; return 1; }
		awk '/^[0-9]/ {print "add mr_chnroute " $1 " -exist"}' "$MR_RULES/chnroute.txt" | ipset restore >/dev/null 2>&1 || {
			echo_date "批量导入 chnroute 网段失败。"
			return 1
		}
	fi
	return 0
}

start_processes() {
	mode="$1"
	[ -z "$mode" ] && mode="gfw"
	[ -x "$MR_XRAY_BIN" ] || { echo_date "缺少私有 Xray 可执行文件：${MR_XRAY_BIN}"; return 1; }
	[ -x "$MR_CDNS_BIN" ] || { echo_date "缺少私有 ChinaDNS-NG 可执行文件：${MR_CDNS_BIN}"; return 1; }

	if ! /bin/sh /koolshare/scripts/mr_sub.sh migrate_schema; then
		return 1
	fi
	if ! mr_verify_xray_schema "$MR_XRAY_JSON"; then
		echo_date "Xray 配置文件缺少 7914 DNS 隧道或必要入站定义，已中止启动。"
		return 1
	fi
	if ! "$MR_XRAY_BIN" run -test -c "$MR_XRAY_JSON" >/dev/null 2>&1; then
		echo_date "Xray 运行配置预检未通过，拒绝切换进程。"
		return 1
	fi

	cfg_hash=$(mr_sha256 "$MR_XRAY_JSON") || { echo_date "计算 xray.json SHA-256 失败。"; return 1; }

	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
	mr_del mr_loaded_cfg_hash

	( exec 8>&- 9>&- 2>/dev/null || true; MR_TX_LOCK_HELD="0"; exec "$MR_XRAY_BIN" run -c "$MR_XRAY_JSON" >/dev/null 2>&1 ) &
	xpid=$!
	printf '%s\n' "$xpid" >"$MR_XRAY_PIDFILE"

	wan_dns=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}')
	case "$wan_dns" in
		''|127.*|0.0.0.0) wan_dns="223.5.5.5" ;;
	esac

	cdns_to=$(mr_get mr_cdns_timeout)
	case "$cdns_to" in
		''|*[!0-9]*|0) cdns_to="" ;;
		*)
			if [ "$cdns_to" -gt 60 ] 2>/dev/null; then
				cdns_to=""
			fi
			;;
	esac
	cdns_life=$(mr_get mr_cdns_tcp_life)
	case "$cdns_life" in
		''|*[!0-9]*|0) cdns_life="3" ;;
		*)
			if [ "$cdns_life" -gt 60 ] 2>/dev/null; then
				cdns_life="3"
			fi
			;;
	esac
	set -- \
		-b 127.0.0.1 \
		-l "${MR_DNS_PORT}" \
		-c "${wan_dns},223.5.5.5" \
		-t "tcp://127.0.0.1#${MR_TRUST_DNS_PORT}?life=${cdns_life}"
	if [ -n "$cdns_to" ]; then
		set -- "$@" -o "$cdns_to"
	fi
	case "$mode" in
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

	sleep 1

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

	mr_set mr_loaded_cfg_hash "$cfg_hash"
	echo_date "双核心启动并通过端口与配置摘要校验（Xray PID: ${live_xpid}, ChinaDNS-NG PID: ${live_cpid}）。"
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
	mv -f "$tmp_conf" "$conf" || { rm -f "$tmp_conf"; return 1; }

	mkdir -p /jffs/scripts || return 1
	if [ ! -f /jffs/scripts/dnsmasq.postconf ]; then
		printf '#!/bin/sh\n' >/jffs/scripts/dnsmasq.postconf || return 1
	fi
	sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
	printf 'if [ -f /jffs/configs/dnsmasq.d/merlinray.conf ] && ! grep -q "conf-dir=/jffs/configs/dnsmasq.d" "$1" 2>/dev/null; then echo "conf-file=/jffs/configs/dnsmasq.d/merlinray.conf" >>"$1"; fi # MERLINRAY_HOOK\n' >>/jffs/scripts/dnsmasq.postconf || return 1
	chmod 0755 /jffs/scripts/dnsmasq.postconf || return 1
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

flush_iptables() {
	while iptables -t nat -D PREROUTING -p tcp -j MERLINRAY >/dev/null 2>&1; do :; done
	iptables -t nat -F MERLINRAY >/dev/null 2>&1 || true
	iptables -t nat -X MERLINRAY >/dev/null 2>&1 || true
}

apply_iptables() {
	mode="$1"
	flush_iptables
	iptables -t nat -N MERLINRAY >/dev/null 2>&1 || { echo_date "创建 NAT 链 MERLINRAY 失败。"; return 1; }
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

teardown_dataplane() {
	TEARDOWN_DNS_OK="0"
	flush_iptables
	if [ -f /jffs/scripts/dnsmasq.postconf ]; then
		sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
	fi
	rm -f /jffs/configs/dnsmasq.d/merlinray.conf
	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
	mr_del mr_loaded_cfg_hash
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	for setname in mr_whitelist mr_blacklist mr_gfwlist mr_chnroute; do
		ipset destroy "$setname" >/dev/null 2>&1 || true
	done
	if mr_restart_and_verify_dnsmasq 3 restore; then
		TEARDOWN_DNS_OK="1"
	else
		TEARDOWN_DNS_OK="0"
	fi
}

do_start() {
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw"; mr_set mr_mode "gfw" ;; esac
	echo_date "正在启动 MerlinV2Ray 透明代理（模式：${mode}）..."
	if ! check_conflicting_proxy; then
		mr_set mr_enable "0"
		return 1
	fi
	if ! setup_ipsets "$mode" || ! start_processes "$mode" || ! setup_dnsmasq "$mode" || ! apply_iptables "$mode"; then
		teardown_dataplane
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
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	mr_set mr_enable "1"
	ensure_maintenance_hooks
	echo_date "MerlinV2Ray 透明代理已启用并挂载防火墙与巡检自愈钩子。"
	return 0
}

do_stop() {
	keep="$1"
	# Publish the user's stop intent first so any queued background task re-reads it inside the lock
	if [ "$keep" != "keep_flag" ]; then
		mr_set mr_enable "0"
	fi
	echo_date "正在停止 MerlinV2Ray 并清理转发与 DNS 规则..."
	teardown_dataplane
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
	if ! check_conflicting_proxy || ! setup_ipsets "$mode" || ! start_processes "$mode" || ! setup_dnsmasq "$mode" || ! apply_iptables "$mode"; then
		teardown_dataplane
		if [ "$(mr_get mr_enable)" = "1" ]; then
			ensure_maintenance_hooks
		fi
		if [ "$TEARDOWN_DNS_OK" = "1" ]; then
			echo_date "热重载未通过，已自动撤下转发与 no-resolv 恢复直连 DNS，并保留定时同步与巡检任务供后续自愈重试。"
		else
			echo_date "热重载未通过，已撤下插件转发与 no-resolv 配置，但 dnsmasq 重启或直连 DNS 恢复未通过！"
		fi
		return 1
	fi
	mr_del mr_dns_restore_failed
	mr_del mr_wd_front_cooldown
	rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts >/dev/null 2>&1 || true
	if [ "$(mr_get mr_enable)" = "1" ]; then
		ensure_maintenance_hooks
	fi
	echo_date "MerlinV2Ray 热重载完成。"
	return 0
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

do_watchdog() {
	# Runs inside the shared transaction lock: re-read the user's switch after any stop/start finished
	[ "$(mr_get mr_enable)" = "1" ] || return 0
	if mr_runtime_procs_alive; then
		# Daemons are alive and listening; if on-disk config or DBus active records drifted, repair them
		# from the live connection instead of restarting Xray and breaking established sessions.
		wd_rl=0
		/bin/sh /koolshare/scripts/mr_sub.sh reconcile_live || wd_rl=$?
		if [ "$wd_rl" = "2" ]; then
			echo_date "Watchdog 检测到运行中连接与磁盘配置或活动记录冲突且无法唯一确认，已保持现有代理进程不重启。"
			return 1
		fi
	fi
	if mr_check_runtime_health; then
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
	fi
	echo_date "Watchdog 检测到核心守护进程退出或配置失步，正在尝试自愈重载..."
	if do_reload; then
		echo_date "Watchdog 自愈重载成功。"
		return 0
	fi
	return 1
}

do_restart_tx() {
	teardown_dataplane
	do_start
}

do_nat() {
	[ "$(mr_get mr_enable)" = "1" ] || return 0
	if mr_check_runtime_health; then
		apply_iptables "$(mr_get mr_mode)"
	else
		do_reload
	fi
}

case "$1" in
	start) mr_with_tx_lock do_start ;;
	stop) mr_with_tx_lock do_stop ;;
	stop_keep_flag) mr_with_tx_lock do_stop "keep_flag" ;;
	restart) mr_with_tx_lock do_restart_tx ;;
	reload) mr_with_tx_lock do_reload ;;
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
			apply)
				if [ "$(mr_get mr_enable)" = "1" ]; then
					mr_rpc_run "$1" mr_with_tx_lock do_start
				else
					mr_rpc_run "$1" mr_with_tx_lock do_stop
				fi
				;;
			restart) mr_rpc_run "$1" mr_with_tx_lock do_reload ;;
			stop) mr_rpc_run "$1" mr_with_tx_lock do_stop ;;
		esac
		;;
esac
