#!/bin/sh
# MerlinV2Ray transparent proxy controller (iptables NAT + ipset + chinadns-ng TCP tunnel + dnsmasq)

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

stop_conflicting_legacy_proxy() {
	if iptables -t nat -L SHADOWSOCKS -n >/dev/null 2>&1; then
		echo_date "检测到同机旧版透明代理占用 SHADOWSOCKS NAT 链，正在平稳停用防端口冲突..."
		if [ -x /koolshare/ss/ssconfig.sh ]; then
			/bin/sh /koolshare/ss/ssconfig.sh stop >/dev/null 2>&1 || true
		fi
	fi
}

setup_ipsets() {
	mode="$1"
	server_host=$(mr_get mr_active_host)
	server_ip=$(resolve_host_ipv4 "$server_host")
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null)

	ipset create mr_whitelist hash:net -exist >/dev/null 2>&1
	ipset flush mr_whitelist >/dev/null 2>&1
	for cidr in \
		0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 \
		169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 \
		224.0.0.0/4 240.0.0.0/4 223.5.5.5/32 119.29.29.29/32; do
		ipset add mr_whitelist "$cidr" -exist >/dev/null 2>&1
	done
	[ -n "$lan_ip" ] && ipset add mr_whitelist "${lan_ip}/24" -exist >/dev/null 2>&1
	[ -n "$server_ip" ] && ipset add mr_whitelist "${server_ip}/32" -exist >/dev/null 2>&1

	ipset create mr_blacklist hash:ip -exist >/dev/null 2>&1
	ipset create mr_gfwlist hash:ip -exist >/dev/null 2>&1

	if [ "$mode" = "chn" ] && [ -s "$MR_RULES/chnroute.txt" ]; then
		ipset create mr_chnroute hash:net -exist >/dev/null 2>&1
		ipset flush mr_chnroute >/dev/null 2>&1
		awk '/^[0-9]/ {print "add mr_chnroute " $1 " -exist"}' "$MR_RULES/chnroute.txt" | ipset restore >/dev/null 2>&1
	fi
}

start_processes() {
	mode="$1"
	[ -z "$mode" ] && mode="gfw"
	[ -x "$MR_XRAY_BIN" ] || { echo_date "缺少私有 Xray 可执行文件：${MR_XRAY_BIN}"; return 1; }
	[ -x "$MR_CDNS_BIN" ] || { echo_date "缺少私有 ChinaDNS-NG 可执行文件：${MR_CDNS_BIN}"; return 1; }

	if [ ! -s "$MR_XRAY_JSON" ]; then
		/bin/sh /koolshare/scripts/mr_sub.sh build || return 1
	fi
	if ! "$MR_XRAY_BIN" run -test -c "$MR_XRAY_JSON" >/dev/null 2>&1; then
		echo_date "Xray 运行配置预检未通过，拒绝切换进程。"
		return 1
	fi

	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"

	"$MR_XRAY_BIN" run -c "$MR_XRAY_JSON" >/dev/null 2>&1 &
	xpid=$!
	printf '%s\n' "$xpid" >"$MR_XRAY_PIDFILE"

	wan_dns=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}')
	case "$wan_dns" in
		''|127.*|0.0.0.0) wan_dns="223.5.5.5" ;;
	esac

	case "$mode" in
		chn)
			"$MR_CDNS_BIN" \
				-b 127.0.0.1 \
				-l "${MR_DNS_PORT}" \
				-c "${wan_dns},223.5.5.5" \
				-t "tcp://127.0.0.1#${MR_TRUST_DNS_PORT}" \
				-g "$MR_RULES/gfwlist.txt" \
				-4 mr_chnroute \
				-N >/dev/null 2>&1 &
			;;
		global)
			"$MR_CDNS_BIN" \
				-b 127.0.0.1 \
				-l "${MR_DNS_PORT}" \
				-c "${wan_dns},223.5.5.5" \
				-t "tcp://127.0.0.1#${MR_TRUST_DNS_PORT}" \
				-g "$MR_RULES/gfwlist.txt" \
				-d gfw \
				-N >/dev/null 2>&1 &
			;;
		*)
			"$MR_CDNS_BIN" \
				-b 127.0.0.1 \
				-l "${MR_DNS_PORT}" \
				-c "${wan_dns},223.5.5.5" \
				-t "tcp://127.0.0.1#${MR_TRUST_DNS_PORT}" \
				-g "$MR_RULES/gfwlist.txt" \
				-d chn \
				-N >/dev/null 2>&1 &
			;;
	esac
	cpid=$!
	printf '%s\n' "$cpid" >"$MR_CDNS_PIDFILE"

	sleep 1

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

	echo_date "双核心启动并通过存活校验（Xray PID: ${live_xpid}, ChinaDNS-NG PID: ${live_cpid}）。"
	return 0
}

setup_dnsmasq() {
	mode="$1"
	mkdir -p /jffs/configs/dnsmasq.d
	conf="/jffs/configs/dnsmasq.d/merlinray.conf"
	: >"$conf"
	if [ "$mode" = "gfw" ] && [ -s "$MR_RULES/gfwlist.txt" ]; then
		awk -v port="$MR_DNS_PORT" '
			/^[a-zA-Z0-9.-]+$/ {
				printf "server=/%s/127.0.0.1#%s\nipset=/%s/mr_gfwlist\n", $1, port, $1
			}
		' "$MR_RULES/gfwlist.txt" >"$conf"
	else
		cat >"$conf" <<EOF
no-resolv
server=127.0.0.1#${MR_DNS_PORT}
EOF
	fi

	mkdir -p /jffs/scripts
	if [ ! -f /jffs/scripts/dnsmasq.postconf ]; then
		printf '#!/bin/sh\n' >/jffs/scripts/dnsmasq.postconf
	fi
	sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null
	printf '[ -f /jffs/configs/dnsmasq.d/merlinray.conf ] && grep -q "conf-dir=/jffs/configs/dnsmasq.d" "$1" 2>/dev/null || echo "conf-file=/jffs/configs/dnsmasq.d/merlinray.conf" >>"$1" # MERLINRAY_HOOK\n' >>/jffs/scripts/dnsmasq.postconf
	chmod 0755 /jffs/scripts/dnsmasq.postconf
	service restart_dnsmasq >/dev/null 2>&1 || true
}

apply_iptables() {
	mode="$1"
	flush_iptables
	iptables -t nat -N MERLINRAY >/dev/null 2>&1
	iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_whitelist dst -j RETURN
	case "$mode" in
		gfw)
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_blacklist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}"
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_gfwlist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}"
			;;
		chn)
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_blacklist dst -j REDIRECT --to-ports "${MR_REDIR_PORT}"
			iptables -t nat -A MERLINRAY -p tcp -m set --match-set mr_chnroute dst -j RETURN
			iptables -t nat -A MERLINRAY -p tcp -j REDIRECT --to-ports "${MR_REDIR_PORT}"
			;;
		global)
			iptables -t nat -A MERLINRAY -p tcp -j REDIRECT --to-ports "${MR_REDIR_PORT}"
			;;
	esac
	iptables -t nat -A PREROUTING -p tcp -j MERLINRAY
}

flush_iptables() {
	while iptables -t nat -D PREROUTING -p tcp -j MERLINRAY >/dev/null 2>&1; do :; done
	iptables -t nat -F MERLINRAY >/dev/null 2>&1 || true
	iptables -t nat -X MERLINRAY >/dev/null 2>&1 || true
}

install_hooks() {
	mkdir -p /jffs/scripts /koolshare/init.d
	for hook in /jffs/scripts/wan-start /jffs/scripts/nat-start; do
		[ -f "$hook" ] || printf '#!/bin/sh\n' >"$hook"
		sed -i '/MERLINRAY_HOOK/d' "$hook" 2>/dev/null
		printf '/bin/sh /koolshare/scripts/mr_config.sh nat >/dev/null 2>&1 & # MERLINRAY_HOOK\n' >>"$hook"
		chmod 0755 "$hook"
	done
	ln -sf /koolshare/scripts/mr_config.sh /koolshare/init.d/S99merlinray.sh 2>/dev/null || true
	if [ "$(mr_get mr_auto_sync)" = "1" ] && type cru >/dev/null 2>&1; then
		cru a mr_sub_sync "15 */6 * * * /bin/sh /koolshare/scripts/mr_sub.sh cron" >/dev/null 2>&1 || true
	elif type cru >/dev/null 2>&1; then
		cru d mr_sub_sync >/dev/null 2>&1 || true
	fi
}

remove_hooks() {
	for hook in /jffs/scripts/wan-start /jffs/scripts/nat-start /jffs/scripts/dnsmasq.postconf; do
		if [ -f "$hook" ]; then
			sed -i '/MERLINRAY_HOOK/d' "$hook" 2>/dev/null
		fi
	done
	rm -f /jffs/configs/dnsmasq.d/merlinray.conf /koolshare/init.d/S99merlinray.sh
	if type cru >/dev/null 2>&1; then
		cru d mr_sub_sync >/dev/null 2>&1 || true
	fi
}

do_start() {
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw"; mr_set mr_mode "gfw" ;; esac
	echo_date "正在启动 MerlinV2Ray 透明代理（模式：${mode}）..."
	stop_conflicting_legacy_proxy
	setup_ipsets "$mode"
	if ! start_processes "$mode"; then
		do_stop "keep_flag"
		mr_set mr_enable "0"
		echo_date "启动失败，已回滚清理并保持原厂直连 DNS。"
		return 1
	fi
	setup_dnsmasq "$mode"
	apply_iptables "$mode"
	install_hooks
	mr_set mr_enable "1"
	echo_date "MerlinV2Ray 透明代理已启用并挂载防火墙自愈钩子。"
	return 0
}

do_stop() {
	keep="$1"
	echo_date "正在停止 MerlinV2Ray 并清理转发与 DNS 规则..."
	flush_iptables
	remove_hooks
	mr_kill_owned "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN"
	mr_kill_owned "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN"
	for setname in mr_whitelist mr_blacklist mr_gfwlist mr_chnroute; do
		ipset destroy "$setname" >/dev/null 2>&1 || true
	done
	service restart_dnsmasq >/dev/null 2>&1 || true
	[ "$keep" = "keep_flag" ] || mr_set mr_enable "0"
	echo_date "MerlinV2Ray 已停用，局域网已恢复直连。"
	return 0
}

do_reload() {
	mode=$(mr_get mr_mode)
	case "$mode" in gfw|chn|global) ;; *) mode="gfw" ;; esac
	setup_ipsets "$mode"
	if ! start_processes "$mode"; then
		do_stop "keep_flag"
		echo_date "热重载失败，已临时回退直连保护 DNS，保留启用标记以便下次同步自动重试恢复。"
		return 1
	fi
	setup_dnsmasq "$mode"
	apply_iptables "$mode"
	install_hooks
	echo_date "MerlinV2Ray 热重载完成。"
	return 0
}

case "$1" in
	start) do_start ;;
	stop) do_stop ;;
	stop_keep_flag) do_stop "keep_flag" ;;
	restart) do_stop "keep_flag"; do_start ;;
	reload) do_reload ;;
	nat)
		if [ "$(mr_get mr_enable)" = "1" ]; then
			x_alive=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
			c_alive=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
			if [ -n "$x_alive" ] && [ -n "$c_alive" ]; then
				apply_iptables "$(mr_get mr_mode)"
			else
				do_start
			fi
		fi
		;;
	*)
		case "$2" in
			apply)
				if [ "$(mr_get mr_enable)" = "1" ]; then
					mr_rpc_run "$1" do_start
				else
					mr_rpc_run "$1" do_stop
				fi
				;;
			restart) mr_rpc_run "$1" do_reload ;;
			stop) mr_rpc_run "$1" do_stop ;;
		esac
		;;
esac
