#!/bin/sh
# Shared POSIX helpers for MerlinV2Ray scripts (BusyBox ash compatible, zero Python dependency)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

MR_DIR="/koolshare/merlinray"
MR_BIN_DIR="$MR_DIR/bin"
MR_XRAY_BIN="$MR_BIN_DIR/xray"
MR_CDNS_BIN="$MR_BIN_DIR/chinadns-ng"
MR_RULES="$MR_DIR/rules"
MR_XRAY_JSON="$MR_DIR/xray.json"
MR_NODES_TSV="$MR_DIR/nodes.tsv"
MR_RESELECT_FILE="$MR_DIR/reselect_required"
MR_PUBKEY_FILE="$MR_DIR/release-pubkey.pem"
MR_LOG="/tmp/upload/mr_log.txt"
MR_LOCK="/var/lock/merlinray.lock"
MR_RUNTIME_STATUS_FILE="/tmp/merlinray_runtime_status.json"
MR_RELOAD_BACKOFF_FILE="/tmp/merlinray_reload_backoff"
MR_GEN_HW_FILE="/tmp/merlinray_active_gen.hw"
if [ -d /var/run ] && [ -w /var/run ]; then
	MR_PID_DIR="/var/run"
else
	MR_PID_DIR="/tmp"
fi
MR_XRAY_PIDFILE="$MR_PID_DIR/merlinray_xray.pid"
MR_LIVE_STATE="$MR_PID_DIR/merlinray_xray.live"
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

mr_set_checked() {
	msc_k="$1"
	msc_v="$2"
	dbus set "${msc_k}=${msc_v}" >/dev/null 2>&1 || return 1
	[ "$(mr_get "$msc_k")" = "$msc_v" ] || return 1
	return 0
}

mr_del_checked() {
	mdc_k="$1"
	dbus remove "$mdc_k" >/dev/null 2>&1 || return 1
	[ -z "$(mr_get "$mdc_k")" ] || return 1
	return 0
}

mr_restore_kv() {
	mrk_k="$1"
	mrk_v="$2"
	if [ -n "$mrk_v" ]; then
		mr_set_checked "$mrk_k" "$mrk_v" || dbus set "${mrk_k}=${mrk_v}" >/dev/null 2>&1 || true
	else
		mr_del_checked "$mrk_k" || dbus remove "$mrk_k" >/dev/null 2>&1 || true
	fi
}

mr_jesc_str() {
	printf '%s' "$1" | awk '{
		gsub(/\\/, "\\\\")
		gsub(/"/, "\\\"")
		gsub(/\r/, "")
		gsub(/\n/, " ")
		gsub(/\t/, " ")
		printf "%s", $0
	}'
}

mr_mono_sec() {
	ms_v=""
	if [ -r /proc/uptime ]; then
		ms_v=$(awk '{printf "%d\n", $1 + 1}' /proc/uptime 2>/dev/null || true)
	fi
	case "$ms_v" in ''|*[!0-9]*|0) ms_v=$(date +%s 2>/dev/null || true) ;; esac
	case "$ms_v" in ''|*[!0-9]*) ms_v="1" ;; esac
	printf '%s\n' "$ms_v"
}

mr_now_epoch() {
	ne_ts=$(date +%s 2>/dev/null || true)
	case "$ne_ts" in ''|*[!0-9]*|0) ne_ts="" ;; esac
	if [ -z "$ne_ts" ] && [ -r /proc/uptime ]; then
		ne_ts=$(awk '{printf "%d\n", $1 + 1}' /proc/uptime 2>/dev/null || true)
	fi
	case "$ne_ts" in ''|*[!0-9]*) ne_ts="1" ;; esac
	printf '%s\n' "$ne_ts"
}

mr_is_reselect_required() {
	if [ "$(mr_get mr_reselect_required)" = "1" ]; then
		if [ ! -f "$MR_RESELECT_FILE" ]; then
			mkdir -p "$MR_DIR" >/dev/null 2>&1 && printf '1\n' >"$MR_RESELECT_FILE" 2>/dev/null || true
		fi
		return 0
	fi
	if [ -f "$MR_RESELECT_FILE" ]; then
		mr_set_checked mr_reselect_required "1" >/dev/null 2>&1 || true
		return 0
	fi
	return 1
}

mr_mark_reselect_required() {
	mmr_ok="0"
	mkdir -p "$MR_DIR" >/dev/null 2>&1 || true
	mmr_tmp="$MR_DIR/.reselect_req.$$"
	if printf '1\n' >"$mmr_tmp" 2>/dev/null && mv -f "$mmr_tmp" "$MR_RESELECT_FILE" 2>/dev/null; then
		if [ "$(tr -d '\r\n ' <"$MR_RESELECT_FILE" 2>/dev/null)" = "1" ]; then
			mmr_ok="1"
		fi
	else
		rm -f "$mmr_tmp" >/dev/null 2>&1 || true
		if printf '1\n' >"$MR_RESELECT_FILE" 2>/dev/null && [ "$(tr -d '\r\n ' <"$MR_RESELECT_FILE" 2>/dev/null)" = "1" ]; then
			mmr_ok="1"
		fi
	fi
	if mr_set_checked mr_reselect_required "1"; then
		mmr_ok="1"
	fi
	[ "$mmr_ok" = "1" ]
}

mr_clear_reselect_required() {
	rm -f "$MR_RESELECT_FILE" >/dev/null 2>&1 || true
	[ ! -e "$MR_RESELECT_FILE" ] || return 1
	mr_del_checked mr_reselect_required || return 1
	return 0
}

mr_with_tx_lock() {
	if [ "${MR_TX_LOCK_HELD:-0}" = "1" ]; then
		"$@"
		return $?
	fi
	tx_lck="/tmp/merlinray_tx.lock"
	tx_flk="/tmp/merlinray_tx.flock"
	tx_use_flock="0"
	if type flock >/dev/null 2>&1; then
		tx_cap="/tmp/.mr_flk_cap.$$"
		if ( exec 9>"$tx_cap" && flock -n 9 ) >/dev/null 2>&1; then
			tx_use_flock="1"
		fi
		rm -f "$tx_cap" >/dev/null 2>&1 || true
	fi
	tx_t0=$(mr_mono_sec)
	if [ "$tx_use_flock" = "1" ]; then
		if ! exec 9>"$tx_flk" 2>/dev/null; then
			echo_date "打开配置事务锁文件失败。"
			return 1
		fi
		tx_flk_wait=0
		while ! flock -n 9 >/dev/null 2>&1; do
			tx_flk_wait=$((tx_flk_wait + 1))
			tx_now=$(mr_mono_sec)
			if [ "$tx_flk_wait" -ge 120 ] || [ $((tx_now - tx_t0)) -ge 30 ]; then
				exec 9>&- 2>/dev/null || true
				echo_date "等待配置事务互斥锁超时，请稍后重试。"
				return 1
			fi
			sleep 0.25 2>/dev/null || sleep 1
		done
	fi
	tx_wait=0
	tx_empty_grace=0
	tx_pid_tmp="/tmp/.mr_tx_pid.$$"
	printf '%s\n' "$$" >"$tx_pid_tmp" 2>/dev/null || {
		[ "$tx_use_flock" = "1" ] && { flock -u 9 2>/dev/null || true; exec 9>&- 2>/dev/null || true; }
		echo_date "创建事务锁进程标识失败。"
		return 1
	}
	while ! mkdir "$tx_lck" 2>/dev/null; do
		tx_owner=$(sed -n '1p' "$tx_lck/pid" 2>/dev/null | tr -d '\r\n ')
		tx_reclaim="0"
		case "$tx_owner" in
			''|*[!0-9]*|0)
				if [ "$tx_use_flock" = "1" ] || [ "$tx_empty_grace" -ge 2 ]; then
					tx_reclaim="1"
				else
					tx_empty_grace=$((tx_empty_grace + 1))
				fi
				;;
			*)
				tx_empty_grace=0
				if [ "$tx_owner" = "$$" ] || ! kill -0 "$tx_owner" 2>/dev/null; then
					tx_reclaim="1"
				fi
				;;
		esac
		tx_reclaimed="0"
		if [ "$tx_reclaim" = "1" ]; then
			rm -rf "$tx_lck" >/dev/null 2>&1 || true
			tx_empty_grace=0
			[ -e "$tx_lck" ] || tx_reclaimed="1"
		fi
		tx_wait=$((tx_wait + 1))
		tx_now=$(mr_mono_sec)
		if [ $((tx_now - tx_t0)) -ge 30 ] || [ "$tx_wait" -ge 240 ]; then
			rm -f "$tx_pid_tmp" >/dev/null 2>&1 || true
			[ "$tx_use_flock" = "1" ] && { flock -u 9 2>/dev/null || true; exec 9>&- 2>/dev/null || true; }
			if [ "$tx_reclaim" = "1" ] && [ "$tx_reclaimed" != "1" ]; then
				echo_date "清理残留配置事务锁目录持续失败且已超过 30 秒等待上限，已放弃本次操作，请检查 /tmp 存储状态后重试。"
			else
				echo_date "等待配置事务互斥锁超时，请稍后重试。"
			fi
			return 1
		fi
		[ "$tx_reclaimed" = "1" ] && continue
		sleep 0.25 2>/dev/null || sleep 1
	done
	if ! mv -f "$tx_pid_tmp" "$tx_lck/pid" 2>/dev/null; then
		rm -f "$tx_pid_tmp" >/dev/null 2>&1 || true
		rm -rf "$tx_lck" >/dev/null 2>&1 || true
		[ "$tx_use_flock" = "1" ] && { flock -u 9 2>/dev/null || true; exec 9>&- 2>/dev/null || true; }
		echo_date "写入配置事务锁属主标识失败。"
		return 1
	fi
	MR_TX_LOCK_HELD="1"
	export MR_TX_LOCK_HELD
	"$@"
	tx_rc=$?
	MR_TX_LOCK_HELD="0"
	export MR_TX_LOCK_HELD
	rm -rf "$tx_lck" >/dev/null 2>&1 || true
	if [ "$tx_use_flock" = "1" ]; then
		flock -u 9 2>/dev/null || true
		exec 9>&- 2>/dev/null || true
	fi
	return "$tx_rc"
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

mr_v6only_inodes() {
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

# Pure BusyBox/POSIX check for whether an IPv6 [::]:port socket accepts IPv4 packets
# when older iproute2 ss omits v6only:1 metadata.
mr_v6wild_covers_ipv4() {
	vw_port="$1"
	vw_host="${2:-127.0.0.1}"
	vw_hex=$(printf '%04X' "$vw_port" 2>/dev/null || true)
	[ -n "$vw_hex" ] || { printf '0\n'; return 0; }
	if [ -r /proc/net/udp ]; then
		if awk -v p=":${vw_hex}" 'NR > 1 && toupper($2) == ("00000000" p) {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp 2>/dev/null; then
			printf '0\n'
			return 0
		fi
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
	if type dig >/dev/null 2>&1; then
		vw_out=$(mr_run_short_timeout dig +time=1 +tries=1 -p "$vw_port" "@${vw_host}" "www.qq.com" A 2>&1 || true)
		if printf '%s\n' "$vw_out" | grep -Eqi 'connection refused'; then
			printf '0\n'
			return 0
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi '(status:|connection timed out)'; then
			printf '1\n'
			return 0
		fi
	fi
	if type nslookup >/dev/null 2>&1; then
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			vw_out=$(mr_run_short_timeout nslookup "www.qq.com" "${vw_host}:${vw_port}" 2>&1 || true)
		else
			vw_out=$(mr_run_short_timeout nslookup "-port=${vw_port}" -timeout=1 -retry=1 "www.qq.com" "$vw_host" 2>&1 || true)
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi 'connection refused'; then
			printf '0\n'
			return 0
		fi
		if printf '%s\n' "$vw_out" | grep -Eqi '(^Server:|timed out|can'\''t resolve|can'\''t find|SERVFAIL|NXDOMAIN|REFUSED)'; then
			printf '1\n'
			return 0
		fi
	fi
	printf '0\n'
}

mr_udp_host_port_listening() {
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
			v6o_list=$(mr_v6only_inodes 2>/dev/null || true)
			if awk -v p=":${hex}" -v v6o=" ${v6o_list} " '
				NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {
					if (index(v6o, " " $10 " ") == 0) { found=1; exit }
				}
				END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null; then
				def_v6o="0"
				if [ -r /proc/sys/net/ipv6/bindv6only ]; then
					[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
				fi
				if [ "$def_v6o" != "1" ] && [ "$(mr_v6wild_covers_ipv4 "$uh_port" "$uh_host" | tr -d '\r\n ')" = "1" ]; then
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

mr_has_insecure_tls_setting() {
	its_src="$1"
	if [ -f "$its_src" ]; then
		grep -Eqi '"(allowInsecure|insecure|skip-cert-verify|skipCertVerify|tlsAllowInsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")' "$its_src" 2>/dev/null && return 0
		return 1
	fi
	printf '%s\n' "$its_src" | grep -Eqi '"(allowInsecure|insecure|skip-cert-verify|skipCertVerify|tlsAllowInsecure)"[ \t]*:[ \t]*(true|1|"true"|"1"|"yes")' 2>/dev/null
}

mr_verify_xray_schema() {
	cfg="$1"
	[ -s "$cfg" ] || return 1
	grep -q '"dns-tunnel"' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_TRUST_DNS_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_REDIR_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"port"[ \t]*:[ \t]*'"${MR_SOCKS_PORT}"'([^0-9]|$)' "$cfg" 2>/dev/null || return 1
	grep -Eq '"outboundTag"[ \t]*:[ \t]*"proxy"' "$cfg" 2>/dev/null || return 1
	! mr_has_insecure_tls_setting "$cfg" || return 1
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

mr_str_sha256() {
	ss_text="$1"
	if type sha256sum >/dev/null 2>&1; then
		printf '%s' "$ss_text" | sha256sum 2>/dev/null | awk '{print $1}'
	elif type openssl >/dev/null 2>&1; then
		printf '%s' "$ss_text" | openssl dgst -sha256 2>/dev/null | awk '{print $NF}'
	else
		return 1
	fi
}

mr_start_ticks() {
	case "$1" in ''|*[!0-9]*) return 1 ;; esac
	awk '{sub(/^.*\) /,""); if ($20 ~ /^[0-9]+$/) print $20}' "/proc/$1/stat" 2>/dev/null
}

mr_valid_digest() {
	case "$1" in *[!0-9a-f]*) return 1 ;; esac
	[ "${#1}" = 64 ]
}

# Pure POSIX awk recursive JSON parser + key-sorted canonical serializer (BusyBox 1.25/1.36 compatible, zero asort/python3).
# mode="norm": canonicalizes input JSON value (stripping volatile "useSystemCA" keys and sorting all object keys).
# mode="extract_proxy": parses multi-line or single-line xray.json and outputs canonicalized outbounds[tag=="proxy"].
mr_json_canon_awk() {
	jca_mode="$1"
	shift
	awk -v MODE="$jca_mode" '
	function skip_ws(   c) {
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (c == " " || c == "\t" || c == "\r" || c == "\n") POS++
			else break
		}
	}
	function parse_str(   start, c, esc) {
		if (substr(SRC, POS, 1) != "\"") { ERR = 1; return "" }
		start = POS
		POS++
		esc = 0
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (esc) {
				esc = 0
				POS++
			} else if (c == "\\") {
				esc = 1
				POS++
			} else if (c == "\"") {
				POS++
				return substr(SRC, start, POS - start)
			} else {
				POS++
			}
		}
		ERR = 1
		return ""
	}
	function unquote_simple(q,   inner) {
		if (length(q) < 2) return ""
		inner = substr(q, 2, length(q) - 2)
		gsub(/\\"/, "\"", inner)
		gsub(/\\\\/, "\\", inner)
		return inner
	}
	function parse_prim(   start, c, tok) {
		start = POS
		while (POS <= LEN) {
			c = substr(SRC, POS, 1)
			if (c == "," || c == "}" || c == "]" || c == " " || c == "\t" || c == "\r" || c == "\n") break
			POS++
		}
		tok = substr(SRC, start, POS - start)
		if (tok == "true" || tok == "false" || tok == "null" || tok ~ /^-?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$/) {
			return tok
		}
		ERR = 1
		return ""
	}
	function parse_arr(depth, is_outbounds,   out, first, elem) {
		POS++
		skip_ws()
		if (substr(SRC, POS, 1) == "]") { POS++; return "[]" }
		out = "["
		first = 1
		while (POS <= LEN && !ERR) {
			LAST_OBJ_TAG = ""
			elem = parse_val(depth + 1, 0)
			if (ERR) return ""
			if (is_outbounds && PROXY_FOUND == "" && LAST_OBJ_TAG == "\"proxy\"") {
				PROXY_FOUND = elem
			}
			out = out (first ? "" : ",") elem
			first = 0
			skip_ws()
			if (substr(SRC, POS, 1) == ",") {
				POS++
				skip_ws()
			} else if (substr(SRC, POS, 1) == "]") {
				POS++
				return out "]"
			} else {
				ERR = 1
				return ""
			}
		}
		ERR = 1
		return ""
	}
	function parse_obj(depth,   id, cnt, k, v, my_tag, i, j, tk, tv, out) {
		POS++
		skip_ws()
		if (substr(SRC, POS, 1) == "}") { POS++; LAST_OBJ_TAG = ""; return "{}" }
		OBJ_SEQ++
		id = OBJ_SEQ
		cnt = 0
		my_tag = ""
		while (POS <= LEN && !ERR) {
			skip_ws()
			k = parse_str()
			if (ERR) return ""
			skip_ws()
			if (substr(SRC, POS, 1) != ":") { ERR = 1; return "" }
			POS++
			skip_ws()
			v = parse_val(depth + 1, (depth == 0 && k == "\"outbounds\"") ? 1 : 0)
			if (ERR) return ""
			if (k == "\"tag\"") my_tag = v
			if (k != "\"useSystemCA\"") {
				cnt++
				OK[id, cnt] = k
				OV[id, cnt] = v
			}
			skip_ws()
			if (substr(SRC, POS, 1) == ",") {
				POS++
				skip_ws()
			} else if (substr(SRC, POS, 1) == "}") {
				POS++
				for (i = 2; i <= cnt; i++) {
					tk = OK[id, i]
					tv = OV[id, i]
					j = i - 1
					while (j >= 1 && OK[id, j] > tk) {
						OK[id, j + 1] = OK[id, j]
						OV[id, j + 1] = OV[id, j]
						j--
					}
					OK[id, j + 1] = tk
					OV[id, j + 1] = tv
				}
				out = "{"
				for (i = 1; i <= cnt; i++) {
					out = out (i > 1 ? "," : "") OK[id, i] ":" OV[id, i]
					delete OK[id, i]
					delete OV[id, i]
				}
				LAST_OBJ_TAG = my_tag
				return out "}"
			} else {
				ERR = 1
				return ""
			}
		}
		ERR = 1
		return ""
	}
	function parse_val(depth, is_outbounds,   c) {
		skip_ws()
		if (POS > LEN) { ERR = 1; return "" }
		c = substr(SRC, POS, 1)
		if (c == "{") return parse_obj(depth)
		if (c == "[") return parse_arr(depth, is_outbounds)
		if (c == "\"") return parse_str()
		return parse_prim()
	}
	BEGIN { SRC = ""; ERR = 0; OBJ_SEQ = 0; PROXY_FOUND = "" }
	{ SRC = SRC (NR > 1 ? "\n" : "") $0 }
	END {
		LEN = length(SRC)
		POS = 1
		res = parse_val(0, 0)
		skip_ws()
		if (ERR || POS <= LEN) exit 1
		if (MODE == "extract_proxy") {
			if (PROXY_FOUND == "") exit 1
			printf "%s\n", PROXY_FOUND
			exit 0
		}
		printf "%s", res
		exit 0
	}' "$@" 2>/dev/null
}

mr_norm_outbound_identity() {
	[ -n "$1" ] || return 1
	printf '%s' "$1" | mr_json_canon_awk norm
}

mr_extract_cfg_proxy_outbound() {
	ecp_cfg="$1"
	[ -s "$ecp_cfg" ] || return 1
	mr_json_canon_awk extract_proxy "$ecp_cfg"
}

# S1 Single Process-Bound Runtime Identity Record:
# <pid> <start_ticks> <cfg_sha256> <node_fp> <name_sha256> <mode> <generation>
# Never stores raw node names, hostnames, URIs, or credentials.
mr_read_live_state() {
	[ -n "$1" ] && [ -f "$MR_LIVE_STATE" ] && [ ! -L "$MR_LIVE_STATE" ] || return 1
	ls_pid=""; ls_ticks=""; ls_cfg=""; ls_fp=""; ls_label=""; ls_mode=""; ls_gen=""; ls_tail=""
	read -r ls_pid ls_ticks ls_cfg ls_fp ls_label ls_mode ls_gen ls_tail <"$MR_LIVE_STATE" || return 1
	[ "$ls_pid" = "$1" ] && [ -n "$ls_ticks" ] && [ -z "$ls_tail" ] || return 1
	mr_valid_digest "$ls_cfg" && mr_valid_digest "$ls_fp" && mr_valid_digest "$ls_label" || return 1
	case "$ls_mode" in gfw|chn|global) ;; *) return 1 ;; esac
	case "$ls_gen" in ''|0|*[!0-9]*) return 1 ;; esac
	[ "$(mr_start_ticks "$1")" = "$ls_ticks" ]
}

mr_write_live_state() {
	(
		umask 077
		lw_pid="$1"
		lw_cfg="$2"
		lw_fp="$3"
		lw_label="$4"
		lw_mode="${5:-gfw}"
		lw_gen="${6:-1}"
		case "$lw_mode" in gfw|chn|global) ;; *) lw_mode="gfw" ;; esac
		case "$lw_gen" in ''|0|*[!0-9]*) lw_gen="1" ;; esac
		lw_ticks=$(mr_start_ticks "$lw_pid") || exit 1
		[ -n "$lw_ticks" ] && mr_valid_digest "$lw_cfg" && mr_valid_digest "$lw_fp" && mr_valid_digest "$lw_label" || exit 1
		lw_tmp="$MR_LIVE_STATE.$$"
		(set -C; printf '%s %s %s %s %s %s %s\n' "$lw_pid" "$lw_ticks" "$lw_cfg" "$lw_fp" "$lw_label" "$lw_mode" "$lw_gen" >"$lw_tmp") || exit 1
		if [ "$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN")" = "$lw_pid" ] &&
		   [ "$(mr_start_ticks "$lw_pid")" = "$lw_ticks" ] && mv -f "$lw_tmp" "$MR_LIVE_STATE"; then
			exit 0
		fi
		rm -f "$lw_tmp"
		exit 1
	)
}

# S2 Single Atomic JSON DBus Active State:
# {"gen":<int>,"fp":"<64hex>","name":"...","host":"...","proto":"...","rot_fp":"...","other_fps":"...","row":<int>}
mr_parse_active_state_raw() {
	pas_raw="$1"
	[ -n "$pas_raw" ] || return 1
	pas_parsed=$(printf '%s' "$pas_raw" | awk '
	function unesc(s,   out, i, c) {
		out = ""
		i = 1
		while (i <= length(s)) {
			c = substr(s, i, 1)
			if (c == "\\" && i < length(s)) {
				i++
				out = out substr(s, i, 1)
			} else {
				out = out c
			}
			i++
		}
		return out
	}
	function jstr(src, key,   pat, rest, i, c, esc) {
		pat = "\"" key "\"[ \t]*:[ \t]*\""
		if (!match(src, pat)) return ""
		rest = substr(src, RSTART + RLENGTH)
		esc = 0
		for (i = 1; i <= length(rest); i++) {
			c = substr(rest, i, 1)
			if (esc) esc = 0
			else if (c == "\\") esc = 1
			else if (c == "\"") return unesc(substr(rest, 1, i - 1))
		}
		return ""
	}
	function jint(src, key,   pat, rest) {
		pat = "\"" key "\"[ \t]*:[ \t]*"
		if (!match(src, pat)) return ""
		rest = substr(src, RSTART + RLENGTH)
		if (match(rest, /^[0-9]+/)) return substr(rest, RSTART, RLENGTH)
		return ""
	}
	{
		s = $0
		if (s !~ /^\{.*\}$/) exit 1
		gen = jint(s, "gen")
		row = jint(s, "row")
		fp = jstr(s, "fp")
		nm = jstr(s, "name")
		ho = jstr(s, "host")
		pr = jstr(s, "proto")
		rfp = jstr(s, "rot_fp")
		ofp = jstr(s, "other_fps")
		if (gen == "" || gen + 0 < 1 || fp !~ /^[0-9a-f]{64}$/ || nm == "" || ho == "") exit 1
		printf "%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n", gen, fp, nm, ho, pr, rfp, ofp, row
	}' 2>/dev/null) || return 1
	as_gen=$(printf '%s\n' "$pas_parsed" | sed -n '1p')
	as_fp=$(printf '%s\n' "$pas_parsed" | sed -n '2p')
	as_name=$(printf '%s\n' "$pas_parsed" | sed -n '3p')
	as_host=$(printf '%s\n' "$pas_parsed" | sed -n '4p')
	as_proto=$(printf '%s\n' "$pas_parsed" | sed -n '5p')
	as_rot_fp=$(printf '%s\n' "$pas_parsed" | sed -n '6p')
	as_other_fps=$(printf '%s\n' "$pas_parsed" | sed -n '7p')
	as_row=$(printf '%s\n' "$pas_parsed" | sed -n '8p')
	[ -n "$as_gen" ] && mr_valid_digest "$as_fp" && [ -n "$as_name" ] && [ -n "$as_host" ]
}

mr_read_gen_hw() {
	rgh_v=""
	if [ -f "$MR_GEN_HW_FILE" ]; then
		rgh_v=$(sed -n '1p' "$MR_GEN_HW_FILE" 2>/dev/null | tr -d '\r\n ')
	fi
	case "$rgh_v" in ''|*[!0-9]*) rgh_v="0" ;; esac
	printf '%s\n' "$rgh_v"
}

mr_record_gen_hw() {
	wgh_v="$1"
	case "$wgh_v" in ''|0|*[!0-9]*) return 0 ;; esac
	wgh_cur=$(mr_read_gen_hw)
	if [ "$wgh_v" -ge "$wgh_cur" ] 2>/dev/null; then
		wgh_tmp="${MR_GEN_HW_FILE}.$$"
		printf '%s\n' "$wgh_v" >"$wgh_tmp" 2>/dev/null && mv -f "$wgh_tmp" "$MR_GEN_HW_FILE" 2>/dev/null || rm -f "$wgh_tmp" >/dev/null 2>&1 || true
	fi
}

mr_next_active_gen() {
	nag_max=$(mr_read_gen_hw)
	nag_raw=$(mr_get mr_active_state)
	if [ -n "$nag_raw" ] && mr_parse_active_state_raw "$nag_raw"; then
		[ "$as_gen" -gt "$nag_max" ] 2>/dev/null && nag_max="$as_gen"
	fi
	nag_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	if [ -n "$nag_xpid" ] && mr_read_live_state "$nag_xpid"; then
		[ "$ls_gen" -gt "$nag_max" ] 2>/dev/null && nag_max="$ls_gen"
	fi
	printf '%s\n' "$((nag_max + 1))"
}

mr_read_active_state() {
	ras_raw=$(mr_get mr_active_state)
	mr_parse_active_state_raw "$ras_raw" || return 1
	if [ "${1:-}" != "allow_stale_gen" ]; then
		ras_hw=$(mr_read_gen_hw)
		if [ "$ras_hw" -gt 0 ] 2>/dev/null && [ "$as_gen" -lt "$ras_hw" ] 2>/dev/null; then
			return 1
		fi
		ras_xpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
		if [ -n "$ras_xpid" ] && mr_read_live_state "$ras_xpid"; then
			if [ "$as_gen" -lt "$ls_gen" ] 2>/dev/null; then
				return 1
			fi
		fi
		mr_record_gen_hw "$as_gen"
	fi
	return 0
}

# An explicit selection or successful sync may rename a node or advance generation without reload.
# Never infer a new loaded configuration from disk or DBus here.
mr_refresh_live_label() {
	rl_pid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN") || return 0
	mr_read_live_state "$rl_pid" || return 0
	mr_read_active_state || return 0
	[ "$as_fp" = "$ls_fp" ] || return 0
	rl_name=$(mr_str_sha256 "$as_name") || return 0
	[ "$rl_name" != "$ls_label" ] || [ "$as_gen" != "$ls_gen" ] || return 0
	[ "$(mr_get mr_loaded_cfg_hash)" = "$ls_cfg" ] &&
		[ "$(mr_sha256 "$MR_XRAY_JSON")" = "$ls_cfg" ] || return 0
	mr_write_live_state "$rl_pid" "$ls_cfg" "$ls_fp" "$rl_name" "$ls_mode" "$as_gen" || echo_date "未能更新运行中节点名称摘要。"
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

# Validates that atomic mr_active_state, legacy display keys, xray.json, and nodes.tsv agree by node_fp.
mr_active_matches_disk() {
	mr_read_active_state || return 1
	am_id="$as_row"
	am_name="$as_name"
	am_host="$as_host"
	am_fp="$as_fp"
	case "$am_id" in ''|0*|*[!0-9]*) return 1 ;; esac
	# Detect any torn/partial legacy display cache drift
	[ "$(mr_get mr_active_node)" = "$am_id" ] &&
		[ "$(mr_get mr_active_name)" = "$am_name" ] &&
		[ "$(mr_get mr_active_host)" = "$am_host" ] &&
		[ "$(mr_get mr_active_fp)" = "$am_fp" ] || return 1
	am_norm=$(mr_extract_cfg_proxy_outbound "$MR_XRAY_JSON") || return 1
	[ -n "$am_norm" ] && [ "$am_fp" = "$(mr_str_sha256 "$am_norm")" ] || return 1
	[ -s "$MR_NODES_TSV" ] || return 0
	am_row=$(awk -F '\t' -v id="$am_id" '$1 == id {n++; row=$0} END {if(n!=1)exit 1; print row}' "$MR_NODES_TSV") || return 1
	IFS='	' read -r am_row_id _am_proto am_row_name am_row_host _am_port am_row_ob <<ROW
$am_row
ROW
	[ "$am_id" = "$am_row_id" ] && [ "$am_name" = "$am_row_name" ] &&
		[ "$am_host" = "$am_row_host" ] && [ -n "$am_row_ob" ] &&
		[ "$am_norm" = "$(mr_norm_outbound_identity "$am_row_ob")" ]
}

# I3 Strict 4-way truth requirement: disk, loaded_cfg_hash, atomic DBus state, AND process-bound .live record must all exist and match.
mr_live_record_matches() {
	[ -n "$1" ] && mr_read_live_state "$1" || return 1
	mr_read_active_state || return 1
	[ "$2" = "$ls_cfg" ] && [ "$as_fp" = "$ls_fp" ] || return 1
	if [ "${3:-}" != "pending_label" ]; then
		[ "$ls_label" = "$(mr_str_sha256 "$as_name")" ] || return 1
		[ "$as_gen" -ge "$ls_gen" ] 2>/dev/null || return 1
	fi
	return 0
}

mr_config_in_sync() {
	! mr_is_reselect_required || return 1
	[ -n "$1" ] || return 1
	hs_disk=$(mr_sha256 "$MR_XRAY_JSON" 2>/dev/null) || return 1
	hs_loaded=$(mr_get mr_loaded_cfg_hash)
	[ -n "$hs_disk" ] && [ "$hs_disk" = "$hs_loaded" ] || return 1
	mr_active_matches_disk || return 1
	mr_live_record_matches "$1" "$hs_loaded" "${2:-}"
}

mr_check_runtime_health() {
	hxpid=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	hcpid=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
	[ -n "$hxpid" ] && [ -n "$hcpid" ] || return 1
	mr_verify_xray_schema "$MR_XRAY_JSON" || return 1
	mr_config_in_sync "$hxpid" "${1:-}" || return 1
	mr_runtime_ports_ok || return 1
	return 0
}

mr_runtime_procs_alive() {
	rpa_x=$(mr_read_owned_pid "$MR_XRAY_PIDFILE" "$MR_XRAY_BIN" || true)
	rpa_c=$(mr_read_owned_pid "$MR_CDNS_PIDFILE" "$MR_CDNS_BIN" || true)
	[ -n "$rpa_x" ] && [ -n "$rpa_c" ] || return 1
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
	if type dig >/dev/null 2>&1; then
		pdo_ans=$(mr_run_short_timeout dig +time=2 +tries=1 +short -p "$pdo_port" "@${pdo_host}" "$pdo_qname" A 2>/dev/null || true)
		if printf '%s\n' "$pdo_ans" | awk '
			/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ && $0 != "0.0.0.0" { ok=1 }
			/^[0-9a-fA-F:]+$/ && index($0, ":") > 0 && $0 != "::" { ok=1 }
			END { exit(ok ? 0 : 1) }'; then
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

mr_fresh_nonce() {
	n_hex=""
	if [ -r /dev/urandom ] && type od >/dev/null 2>&1; then
		n_hex=$(dd if=/dev/urandom bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
	fi
	[ -n "$n_hex" ] || n_hex="$$$(date +%S 2>/dev/null || echo 0)"
	printf '%s\n' "$n_hex"
}

mr_list_udp_port_owners() {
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
		v6o_list=$(mr_v6only_inodes 2>/dev/null || true)
		def_v6o="0"
		v6w_dual="0"
		if [ -r /proc/sys/net/ipv6/bindv6only ]; then
			[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
		fi
		if [ "$def_v6o" != "1" ] && awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" && index(v6o, " " $10 " ") == 0 {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6w_dual=$(mr_v6wild_covers_ipv4 "$lupo_port" "127.0.0.1" | tr -d '\r\n ')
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
			lnk=$(readlink "$fd" 2>/dev/null || true)
			if [ "$lnk" = "socket:[${sino}]" ]; then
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

mr_endpoint_owner_for_host() {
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

mr_dnsmasq_gens_for_hosts() {
	dgh_port="$1"
	dgh_hosts="$2"
	[ -n "$dgh_hosts" ] || return 0
	dgh_rows=$(mr_list_udp_port_owners "$dgh_port" || true)
	[ -n "$dgh_rows" ] || return 0
	dgh_out=""
	for fh in $dgh_hosts; do
		mrow=$(mr_endpoint_owner_for_host "$fh" "$dgh_rows")
		[ -n "$mrow" ] || continue
		m_pid=$(printf '%s' "$mrow" | cut -d '|' -f 3)
		m_comm=$(printf '%s' "$mrow" | cut -d '|' -f 4)
		m_st=$(printf '%s' "$mrow" | cut -d '|' -f 5)
		m_cmd=$(tr '\000' ' ' <"/proc/$m_pid/cmdline" 2>/dev/null || true)
		case "$m_cmd" in *"/state/dnsmasq"*) continue ;; esac
		if [ "$m_comm" = "dnsmasq" ] && [ -n "$m_pid" ] && [ -n "$m_st" ]; then
			tok="${m_pid}:${m_st}"
			case " $dgh_out " in *" $tok "*) ;; *) dgh_out="${dgh_out:+$dgh_out }$tok" ;; esac
		fi
	done
	printf '%s\n' "$dgh_out"
}

mr_detect_dns_frontend() {
	MR_FRONT_HOST="127.0.0.1"
	MR_FRONT_HOSTS="127.0.0.1"
	MR_MANAGED_FRONT_HOSTS=""
	MR_CUSTOM_FRONT_HOSTS=""
	MR_FRONT_PORT=""
	MR_FRONT_CUSTOM="0"
	MR_FRONT_OWNER="firmware"
	MR_FRONT_LISTENING="0"

	found_hosts=""
	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! mr_is_elf "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shosts=$(awk '{
			line = $0
			while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
				print substr(line, RSTART + 17, RLENGTH - 17)
				line = substr(line, RSTART + RLENGTH)
			}
		}' "$svc_bin" 2>/dev/null || true)
		[ -n "$sp" ] && MR_FRONT_PORT="$sp"
		[ -n "$shosts" ] && found_hosts="$shosts"
	fi

	extra_cfgs=""
	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/comm" ] || continue
		[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
		pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
		case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
		if [ -z "$MR_FRONT_PORT" ]; then
			pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
			[ -n "$pp" ] && MR_FRONT_PORT="$pp"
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

	if [ -z "$MR_FRONT_PORT" ]; then
		if [ "$cfg_port" = "0" ]; then
			MR_FRONT_PORT="0"
			MR_FRONT_CUSTOM="1"
		elif [ -n "$cfg_port" ]; then
			MR_FRONT_PORT="$cfg_port"
		else
			MR_FRONT_PORT="53"
		fi
	fi
	if [ -z "$found_hosts" ] && [ -n "$cfg_hosts" ]; then
		found_hosts="$cfg_hosts"
	fi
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

	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && MR_FRONT_PORT="$MR_PROBE_FRONT_PORT"
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null | awk '{print $1}' || true)
	bound_dnsmasq_hosts=""
	wildcard_bound="0"
	owner_rows=""

	if [ "$MR_FRONT_PORT" = "0" ]; then
		MR_FRONT_CUSTOM="1"
	else
		owner_rows=$(mr_list_udp_port_owners "$MR_FRONT_PORT" || true)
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
			done <<EOF_OWN
$owner_rows
EOF_OWN
		fi
	fi

	if [ -n "${MR_PROBE_FRONT_HOST:-}" ]; then
		MR_FRONT_HOST="$MR_PROBE_FRONT_HOST"
		MR_FRONT_HOSTS="$MR_PROBE_FRONT_HOST"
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
			MR_FRONT_HOSTS="$dedup_hosts"
			MR_FRONT_HOST="${primary_host:-127.0.0.1}"
		else
			MR_FRONT_HOST="127.0.0.1"
			MR_FRONT_HOSTS="127.0.0.1"
		fi
	fi

	if [ "$MR_FRONT_PORT" != "0" ]; then
		for fh in $MR_FRONT_HOSTS; do
			mrow=$(mr_endpoint_owner_for_host "$fh" "$owner_rows")
			if [ -z "$mrow" ]; then
				MR_MANAGED_FRONT_HOSTS="${MR_MANAGED_FRONT_HOSTS:+$MR_MANAGED_FRONT_HOSTS }$fh"
			else
				m_comm=$(printf '%s' "$mrow" | cut -d '|' -f 4)
				if [ "$m_comm" = "dnsmasq" ]; then
					MR_MANAGED_FRONT_HOSTS="${MR_MANAGED_FRONT_HOSTS:+$MR_MANAGED_FRONT_HOSTS }$fh"
				else
					MR_CUSTOM_FRONT_HOSTS="${MR_CUSTOM_FRONT_HOSTS:+$MR_CUSTOM_FRONT_HOSTS }$fh"
				fi
			fi
		done
		if [ -z "$MR_MANAGED_FRONT_HOSTS" ] && [ -n "$MR_CUSTOM_FRONT_HOSTS" ]; then
			MR_FRONT_CUSTOM="1"
		else
			MR_FRONT_CUSTOM="0"
			for mfh in $MR_MANAGED_FRONT_HOSTS; do
				MR_FRONT_HOST="$mfh"
				break
			done
		fi
	fi

	if [ "$MR_FRONT_PORT" != "0" ] && mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
		MR_FRONT_LISTENING="1"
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
	p_mode="${1:-auto}"
	if [ "$p_mode" = "auto" ]; then
		if [ "$(mr_get mr_enable)" = "1" ]; then
			p_mode="proxy"
		else
			p_mode="direct"
		fi
	fi
	mr_detect_dns_frontend
	if [ "$MR_FRONT_PORT" = "0" ]; then
		printf 'unverified\n'
		return 0
	fi
	probe_targets="${MR_MANAGED_FRONT_HOSTS:-$MR_FRONT_HOSTS}"
	if ! mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
		printf '0\n'
		return 0
	fi

	if [ "$p_mode" = "direct" ] && [ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]; then
		for active_cf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf; do
			if [ -r "$active_cf" ] && grep -Eq '(merlinray\.conf|127\.0\.0\.1#7913)' "$active_cf" 2>/dev/null; then
				printf '0\n'
				return 0
			fi
		done
	fi

	nc=$(mr_fresh_nonce)
	for fh in $probe_targets; do
		if ! mr_udp_host_port_listening "$fh" "$MR_FRONT_PORT"; then
			printf '0\n'
			return 0
		fi
		if [ "$p_mode" = "proxy" ]; then
			h_ok="0"
			any_unver="0"
			for qd in "www.qq.com" "inside${nc}.example.test" "www.google.com" "mrprobe-${nc}.github.io"; do
				r=$(mr_probe_dns_one "$fh" "$MR_FRONT_PORT" "$qd" | tr -d '\r\n ')
				if [ "$r" = "1" ]; then
					h_ok="1"
					break
				elif [ "$r" = "unverified" ]; then
					any_unver="1"
				fi
			done
			if [ "$h_ok" != "1" ]; then
				if [ "$any_unver" = "1" ]; then
					printf 'unverified\n'
				else
					printf '0\n'
				fi
				return 0
			fi
		else
			plain_ok="0"
			any_unver="0"
			for qd in "inside${nc}.example.test" "www.qq.com" "www.baidu.com"; do
				r=$(mr_probe_dns_one "$fh" "$MR_FRONT_PORT" "$qd" | tr -d '\r\n ')
				if [ "$r" = "1" ]; then
					plain_ok="1"
					break
				elif [ "$r" = "unverified" ]; then
					any_unver="1"
				fi
			done
			if [ "$plain_ok" != "1" ]; then
				if [ "$any_unver" = "1" ]; then
					printf 'unverified\n'
				else
					printf '0\n'
				fi
				return 0
			fi
			split_ok="0"
			for sqd in "listed${nc}.0rz.tw" "mrprobe-${nc}.github.io"; do
				sr=$(mr_probe_dns_one "$fh" "$MR_FRONT_PORT" "$sqd" | tr -d '\r\n ')
				if [ "$sr" = "1" ]; then
					split_ok="1"
					break
				fi
			done
			if [ "$split_ok" != "1" ]; then
				wan_h=$(nvram get wan0_dns 2>/dev/null | awk '{print $1}' || true)
				case "$wan_h" in ''|127.*|0.0.0.0) wan_h="223.5.5.5" ;; esac
				wan_h="${MR_PROBE_DIRECT_HOST:-$wan_h}"
				wan_p="${MR_PROBE_DIRECT_PORT:-53}"
				for sqd in "listed${nc}.0rz.tw" "mrprobe-${nc}.github.io"; do
					wr=$(mr_probe_dns_one "$wan_h" "$wan_p" "$sqd" | tr -d '\r\n ')
					if [ "$wr" = "1" ]; then
						printf '0\n'
						return 0
					fi
				done
			fi
		fi
	done
	printf '1\n'
}

mr_restart_and_verify_dnsmasq() {
	max_tries="${1:-3}"
	mode_ctx="${2:-restore}"
	MR_DNS_RESTORE_RESULT="failed"
	mr_detect_dns_frontend
	if [ "$MR_FRONT_PORT" = "0" ]; then
		if service restart_dnsmasq >/dev/null 2>&1; then
			mr_del mr_dns_restore_failed
			MR_DNS_RESTORE_RESULT="unverified"
			return 0
		fi
		[ "$mode_ctx" = "restore" ] && mr_set mr_dns_restore_failed "1"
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
	probe_kind="direct"
	[ "$mode_ctx" = "watchdog" ] && probe_kind="proxy"
	r_try=1
	while [ "$r_try" -le "$max_tries" ]; do
		pre_gens=""
		if [ "$mode_ctx" = "restore" ] && [ "$need_live_verify" = "1" ]; then
			pre_gens=$(mr_dnsmasq_gens_for_hosts "$MR_FRONT_PORT" "${MR_MANAGED_FRONT_HOSTS:-$MR_FRONT_HOSTS}" || true)
		fi
		svc_rc=0
		service restart_dnsmasq >/dev/null 2>&1 || svc_rc=$?
		if [ "$svc_rc" -eq 0 ]; then
			if [ "$need_live_verify" = "0" ]; then
				mr_del mr_dns_restore_failed
				MR_DNS_RESTORE_RESULT="restored"
				return 0
			fi
			mr_detect_dns_frontend
			check_targets="${MR_MANAGED_FRONT_HOSTS:-$MR_FRONT_HOSTS}"
			w_i=0
			while [ "$w_i" -lt 6 ]; do
				all_up="1"
				for cfh in $check_targets; do
					if ! mr_udp_host_port_listening "$cfh" "$MR_FRONT_PORT"; then
						all_up="0"
						break
					fi
				done
				[ "$all_up" = "1" ] && break
				sleep 0.1 2>/dev/null || sleep 1
				w_i=$((w_i + 1))
			done
			gen_stale="0"
			if [ "$mode_ctx" = "restore" ] && [ -n "$pre_gens" ]; then
				post_gens=$(mr_dnsmasq_gens_for_hosts "$MR_FRONT_PORT" "$check_targets" || true)
				for og in $pre_gens; do
					case " $post_gens " in
						*" $og "*) gen_stale="1" ;;
					esac
				done
			fi
			if [ "$gen_stale" = "0" ] && mr_udp_host_port_listening "$MR_FRONT_HOST" "$MR_FRONT_PORT"; then
				fp_res=$(mr_probe_dns_frontend "$probe_kind" | tr -d '\r\n ')
				if [ "$fp_res" = "1" ]; then
					mr_del mr_dns_restore_failed
					MR_DNS_RESTORE_RESULT="restored"
					return 0
				elif [ "$fp_res" = "unverified" ]; then
					sleep 0.35 2>/dev/null || sleep 1
					still_up="1"
					for cfh in $check_targets; do
						if ! mr_udp_host_port_listening "$cfh" "$MR_FRONT_PORT"; then
							still_up="0"
							break
						fi
					done
					if [ "$still_up" = "1" ]; then
						mr_del mr_dns_restore_failed
						MR_DNS_RESTORE_RESULT="unverified"
						return 0
					fi
				fi
			fi
		fi
		if [ "$r_try" -lt "$max_tries" ]; then
			sleep 0.25 2>/dev/null || sleep 1
		fi
		r_try=$((r_try + 1))
	done
	[ "$mode_ctx" = "restore" ] && mr_set mr_dns_restore_failed "1"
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

mr_plugin_version() {
	mpv_v=""
	if [ -r "$MR_DIR/version" ]; then
		mpv_v=$(sed -n '1p' "$MR_DIR/version" 2>/dev/null | tr -d '\r\n ')
	fi
	[ -n "$mpv_v" ] || mpv_v=$(mr_get mr_version)
	[ -n "$mpv_v" ] || mpv_v="1.0.14"
	printf '%s\n' "$mpv_v"
}

mr_cmp_dotted_ver() {
	awk -v a="$1" -v b="$2" '
	BEGIN {
		if (a !~ /^[0-9]+(\.[0-9]+)*$/ || b !~ /^[0-9]+(\.[0-9]+)*$/) { print "invalid"; exit 0 }
		na = split(a, pa, "."); nb = split(b, pb, ".")
		n = (na > nb ? na : nb)
		for (i = 1; i <= n; i++) {
			va = (i <= na ? pa[i] + 0 : 0)
			vb = (i <= nb ? pb[i] + 0 : 0)
			if (va > vb) { print "1"; exit 0 }
			if (va < vb) { print "-1"; exit 0 }
		}
		print "0"
	}'
}

mr_fetch_manifest() {
	url="$1"
	dest="$2"
	curl_bin=$(command -v curl 2>/dev/null || true)
	[ -z "$curl_bin" ] && [ -x /usr/sbin/curl ] && curl_bin="/usr/sbin/curl"
	[ -z "$curl_bin" ] && [ -x /koolshare/bin/curl ] && curl_bin="/koolshare/bin/curl"
	[ -n "$curl_bin" ] || return 1
	ua_ver=$(mr_plugin_version)
	set -- -4fsSL --connect-timeout 10 --max-time 45 -A "MerlinV2Ray/${ua_ver}"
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
	return 1
}

mr_fetch_url() {
	url="$1"
	dest="$2"
	curl_bin="curl"
	[ -x /usr/sbin/curl ] && curl_bin="/usr/sbin/curl"
	[ -x /koolshare/bin/curl ] && curl_bin="/koolshare/bin/curl"
	ua_ver=$(mr_plugin_version)
	set -- -4fsSL --connect-timeout 10 --max-time 45 -A "MerlinV2Ray/${ua_ver}"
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
		wget -q -T 30 -U "MerlinV2Ray/${ua_ver}" -O "$dest" "$url" 2>/dev/null && return 0
	fi
	return 1
}

mr_rpc_run() {
	req_id="$1"
	shift
	mkdir -p /tmp/upload /var/lock
	rpc_use_flk="0"
	if type flock >/dev/null 2>&1; then
		rpc_cap="/tmp/.mr_rpc_cap.$$"
		if ( exec 8>"$rpc_cap" && flock -n 8 ) >/dev/null 2>&1; then
			rpc_use_flk="1"
		fi
		rm -f "$rpc_cap" >/dev/null 2>&1 || true
	fi
	if [ "$rpc_use_flk" = "1" ]; then
		exec 8>"$MR_LOCK"
		if ! flock -n 8; then
			exec 8>&- 2>/dev/null || true
			http_response "busy"
			return 1
		fi
	fi
	: >"$MR_LOG"
	http_response "$req_id"
	"$@" >>"$MR_LOG" 2>&1
	rc=$?
	echo "XU6J03M6" >>"$MR_LOG"
	if [ "$rpc_use_flk" = "1" ]; then
		flock -u 8 2>/dev/null || true
		exec 8>&- 2>/dev/null || true
	fi
	return "$rc"
}
