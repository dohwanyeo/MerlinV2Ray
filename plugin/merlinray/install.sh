#!/bin/sh
# MerlinV2Ray transactional installer (verified pre-mutation backup + staged restore + schema migration)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MODULE="merlinray"
PLVER=$(sed -n '1p' "$DIR/version" 2>/dev/null | tr -d '\r\n ')
[ -z "$PLVER" ] && PLVER="1.0.5"
PKG_ARCH=$(sed -n '1p' "$DIR/.arch" 2>/dev/null | tr -d '\r\n ')
BACKUP_DIR="/tmp/mr_install_bak.$$"
HAD_PREV_INSTALL="0"
BACKUP_VERIFIED="0"
KEEP_BACKUP_ON_EXIT="0"
DNS_RESTORE_FAILED="0"
PREV_VER=""
WAS_ENABLED="0"

echo_date() {
	printf '【%s】: %s\n' "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')" "$*"
}

calc_sha256_file() {
	f="$1"
	[ -f "$f" ] || return 1
	if type sha256sum >/dev/null 2>&1; then
		sha256sum "$f" 2>/dev/null | awk '{print $1}'
	elif type openssl >/dev/null 2>&1; then
		openssl dgst -sha256 "$f" 2>/dev/null | awk '{print $NF}'
	else
		return 1
	fi
}

exit_install() {
	code="$1"
	rm -rf "/tmp/$MODULE" >/dev/null 2>&1 || true
	if [ "$KEEP_BACKUP_ON_EXIT" != "1" ]; then
		rm -rf "$BACKUP_DIR" >/dev/null 2>&1 || true
	fi
	if [ "$code" = "0" ]; then
		echo_date "MerlinV2Ray v${PLVER} (${PKG_ARCH}) 安装完成！"
	else
		if [ "$KEEP_BACKUP_ON_EXIT" = "1" ]; then
			echo_date "MerlinV2Ray 安装中止（错误码：${code}），应急恢复快照已保留于 ${BACKUP_DIR}。"
		elif [ "$DNS_RESTORE_FAILED" = "1" ]; then
			echo_date "MerlinV2Ray 安装中止（错误码：${code}），插件配置已回滚保留，但路由器直连 DNS 恢复未通过，请检查 dnsmasq 服务！"
		else
			echo_date "MerlinV2Ray 安装中止（错误码：${code}），路由器原有环境已保持安全。"
		fi
	fi
	echo "XU6J03M6"
	exit "$code"
}

abort_pre_mutation() {
	echo_date "升级前置检查未通过：$1（未停止旧进程、未改动 /koolshare 任何文件）。"
	exit_install 1
}

get_model() {
	ODMPID=$(nvram get odmpid 2>/dev/null)
	PRODUCTID=$(nvram get productid 2>/dev/null)
	if [ -n "$ODMPID" ]; then
		MODEL="$ODMPID"
	else
		MODEL="$PRODUCTID"
	fi
}

detect_skin() {
	UI_TYPE="ASUSWRT"
	SC_SKIN=$(nvram get sc_skin 2>/dev/null)
	if [ -n "$SC_SKIN" ]; then
		UI_TYPE="$SC_SKIN"
		return 0
	fi
	if [ -f /www/css/difference.css ] && grep -q "2ED9C3" /www/css/difference.css 2>/dev/null; then
		UI_TYPE="TS"
	elif [ -f /www/form_style.css ] && grep -q "D0982C" /www/form_style.css 2>/dev/null; then
		UI_TYPE="TUF"
	elif [ -f /www/form_style.css ] && grep -q "2071044" /www/form_style.css 2>/dev/null; then
		UI_TYPE="ROG"
	else
		case "$MODEL" in
			GT-*|ROG*) UI_TYPE="ROG" ;;
			TUF-*) UI_TYPE="TUF" ;;
			TX-*) UI_TYPE="TS" ;;
			*) UI_TYPE="ASUSWRT" ;;
		esac
	fi
}

check_platform_gate() {
	if [ ! -d "/koolshare" ] || [ ! -x "/usr/bin/skipd" ]; then
		abort_pre_mutation "未检测到软件中心环境（缺少 /koolshare 或 /usr/bin/skipd）"
	fi
	UNAME_M=$(uname -m 2>/dev/null)
	KVER=$(uname -r 2>/dev/null | awk -F '.' '{print $1"."$2}')
	case "$PKG_ARCH" in
		arm)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "2.6" ] || \
				abort_pre_mutation "平台不匹配：arm 包要求 armv7l + Linux 2.6，当前为 ${UNAME_M} + ${KVER}"
			;;
		hnd)
			case "$UNAME_M" in armv7l|aarch64) ;; *) abort_pre_mutation "架构不匹配：${UNAME_M}" ;; esac
			case "$KVER" in 4.1|4.19) ;; *) abort_pre_mutation "内核不匹配：hnd 包要求 4.1/4.19，当前 ${KVER}" ;; esac
			;;
		hnd_v8)
			[ "$UNAME_M" = "aarch64" ] || abort_pre_mutation "64位 hnd_v8 包要求 aarch64，当前 ${UNAME_M}（请改用 hnd 包）"
			case "$KVER" in 4.1|4.19) ;; *) abort_pre_mutation "内核不匹配：hnd_v8 要求 4.1/4.19，当前 ${KVER}" ;; esac
			;;
		qca)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "4.4" ] || \
				abort_pre_mutation "平台不匹配：qca 包要求 armv7l + Linux 4.4，当前 ${UNAME_M} + ${KVER}"
			;;
		mtk)
			[ "$UNAME_M" = "aarch64" ] && [ "$KVER" = "5.4" ] || \
				abort_pre_mutation "平台不匹配：mtk 包要求 aarch64 + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
			;;
		ipq32)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "5.4" ] || \
				abort_pre_mutation "平台不匹配：ipq32 包要求 armv7l + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
			;;
		ipq64)
			[ "$UNAME_M" = "aarch64" ] && [ "$KVER" = "5.4" ] || \
				abort_pre_mutation "平台不匹配：ipq64 包要求 aarch64 + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
			;;
		*)
			abort_pre_mutation "未知安装包架构标识：${PKG_ARCH}"
			;;
	esac
}

check_jffs_space() {
	JFFS_AVAIL=$(df -k /jffs 2>/dev/null | awk 'NR==2 {print $4}')
	[ -z "$JFFS_AVAIL" ] && JFFS_AVAIL=$(df -k /koolshare 2>/dev/null | awk 'NR==2 {print $4}')
	if [ -n "$JFFS_AVAIL" ]; then
		RECLAIM=0
		if [ -d /koolshare/merlinray/bin ]; then
			OLD_KB=$(du -sk /koolshare/merlinray/bin 2>/dev/null | awk '{print $1}')
			[ -n "$OLD_KB" ] && RECLAIM="$OLD_KB"
		fi
		NEED_KB=$(du -sk "$DIR" 2>/dev/null | awk '{print $1}')
		[ -z "$NEED_KB" ] && NEED_KB=7800
		EFF_AVAIL=$((JFFS_AVAIL + RECLAIM))
		MIN_REQ=$((NEED_KB + 1536))
		if [ "$EFF_AVAIL" -lt "$MIN_REQ" ]; then
			abort_pre_mutation "JFFS 分区可用空间不足：当前有效可用 ${EFF_AVAIL}KB，安全安装需 ${MIN_REQ}KB"
		fi
		echo_date "JFFS 空间预检通过：可用 ${JFFS_AVAIL}KB，安装包解压占用约 ${NEED_KB}KB。"
	fi
}

backup_one_file() {
	src_file="$1"
	rel_key="$2"
	dst_file="$BACKUP_DIR/$rel_key"
	[ -f "$src_file" ] || return 0
	mkdir -p "$(dirname "$dst_file")" || return 1
	cp -f "$src_file" "$dst_file" || return 1
	s_sha=$(calc_sha256_file "$src_file") || return 1
	d_sha=$(calc_sha256_file "$dst_file") || return 1
	[ -n "$s_sha" ] && [ "$s_sha" = "$d_sha" ] || return 1
	printf '%s\t%s\n' "$s_sha" "$rel_key" >>"$BACKUP_DIR/manifest.tsv" || return 1
	return 0
}

backup_existing_install() {
	if [ -d /koolshare/merlinray ] || [ "$(dbus get softcenter_module_merlinray_install 2>/dev/null)" = "1" ]; then
		HAD_PREV_INSTALL="1"
		PREV_VER=$(dbus get mr_version 2>/dev/null)
		[ -z "$PREV_VER" ] && [ -f /koolshare/merlinray/version ] && PREV_VER=$(sed -n '1p' /koolshare/merlinray/version 2>/dev/null | tr -d '\r\n ')
		mkdir -p "$BACKUP_DIR/merlinray" "$BACKUP_DIR/scripts" "$BACKUP_DIR/webs" "$BACKUP_DIR/res" || \
			abort_pre_mutation "创建事务备份目录 ${BACKUP_DIR} 失败"
		: >"$BACKUP_DIR/manifest.tsv" || abort_pre_mutation "初始化备份校验清单失败"

		if [ -d /koolshare/merlinray ]; then
			file_list="$BACKUP_DIR/.src_files"
			find /koolshare/merlinray -type f >"$file_list" 2>/dev/null || abort_pre_mutation "扫描现有配置目录失败"
			while IFS= read -r f || [ -n "$f" ]; do
				[ -n "$f" ] || continue
				rel="merlinray/${f#/koolshare/merlinray/}"
				backup_one_file "$f" "$rel" || abort_pre_mutation "备份现有文件 ${f} 失败或校验不一致"
			done <"$file_list"
			rm -f "$file_list"
		fi

		for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh uninstall_merlinray.sh; do
			backup_one_file "/koolshare/scripts/$s" "scripts/$s" || abort_pre_mutation "备份脚本 ${s} 失败"
		done
		backup_one_file /koolshare/webs/Module_merlinray.asp "webs/Module_merlinray.asp" || abort_pre_mutation "备份前端页面失败"
		backup_one_file /koolshare/res/merlinray.css "res/merlinray.css" || abort_pre_mutation "备份样式文件失败"
		backup_one_file /koolshare/res/icon-merlinray.png "res/icon-merlinray.png" || abort_pre_mutation "备份图标文件失败"

		BACKUP_VERIFIED="1"
		echo_date "已完成旧版 v${PREV_VER:-unknown} 完整快照与 SHA-256 清单核验。"
	fi
}

kill_pid_safely() {
	kpid="$1"
	case "$kpid" in ''|*[!0-9]*) return 0 ;; esac
	[ "$kpid" = "$$" ] && return 0
	kill -0 "$kpid" 2>/dev/null || return 0
	kill "$kpid" >/dev/null 2>&1 || true
	kw=0
	while [ "$kw" -lt 5 ]; do
		kill -0 "$kpid" 2>/dev/null || return 0
		if [ -r "/proc/$kpid/stat" ]; then
			kst=$(sed 's/^.*)//' "/proc/$kpid/stat" 2>/dev/null | awk '{print $1}')
			[ "$kst" = "Z" ] && return 0
		fi
		sleep 1
		kw=$((kw + 1))
	done
	kill -9 "$kpid" >/dev/null 2>&1 || true
}

pause_previous_merlinray_daemons() {
	# Never invoke previous version mr_config.sh (avoids stopping third-party shared processes)
	for pf in /var/run/merlinray_cdns.pid /tmp/merlinray_cdns.pid /var/run/merlinray_xray.pid /tmp/merlinray_xray.pid; do
		if [ -f "$pf" ]; then
			opid=$(sed -n '1p' "$pf" 2>/dev/null | tr -d '\r\n ')
			if [ -n "$opid" ] && [ -r "/proc/$opid/cmdline" ]; then
				ocmd=$(tr '\000' ' ' <"/proc/$opid/cmdline" 2>/dev/null || true)
				case "$ocmd" in
					*"/koolshare/merlinray/"*) kill_pid_safely "$opid" ;;
				esac
			fi
			rm -f "$pf" >/dev/null 2>&1 || true
		fi
	done

	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/cmdline" ] || continue
		ppid=${pdir#/proc/}
		[ "$ppid" = "$$" ] && continue
		pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
		case "$pcmd" in
			*"/koolshare/merlinray/bin/"*|*"/koolshare/merlinray/xray.json"*|*"/koolshare/merlinray/rules/"*)
				kill_pid_safely "$ppid"
				;;
		esac
	done

	while iptables -t nat -D PREROUTING -p tcp -j MERLINRAY >/dev/null 2>&1; do :; done
	iptables -t nat -F MERLINRAY >/dev/null 2>&1 || true
	iptables -t nat -X MERLINRAY >/dev/null 2>&1 || true
	if [ -f /jffs/configs/dnsmasq.d/merlinray.conf ] || grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null; then
		rm -f /jffs/configs/dnsmasq.d/merlinray.conf
		[ -f /jffs/scripts/dnsmasq.postconf ] && sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
		service restart_dnsmasq >/dev/null 2>&1 || true
	fi
	dbus remove mr_loaded_cfg_hash >/dev/null 2>&1 || true
}

verify_staged_merlinray_restore() {
	stage_root="$1"
	awk -F '\t' '$2 ~ /^merlinray\// {print $1 "\t" substr($2, 11)}' "$BACKUP_DIR/manifest.tsv" >"$BACKUP_DIR/.mr_manifest" || return 1
	while IFS="$(printf '\t')" read -r exp_sha sub_rel || [ -n "$sub_rel" ]; do
		[ -n "$sub_rel" ] || continue
		cand_file="$stage_root/$sub_rel"
		[ -f "$cand_file" ] || return 1
		act_sha=$(calc_sha256_file "$cand_file") || return 1
		[ "$act_sha" = "$exp_sha" ] || return 1
	done <"$BACKUP_DIR/.mr_manifest"
	return 0
}

is_elf_file() {
	f="$1"
	[ -r "$f" ] || return 1
	if type od >/dev/null 2>&1; then
		m=$(dd if="$f" bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
		[ "$m" = "7f454c46" ] && return 0
		return 1
	fi
	head -c 4 "$f" 2>/dev/null | grep -q "ELF"
}

tcp_port_listening() {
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

udp_port_listening() {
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

udp_host_port_listening() {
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

RESTORE_DNS_PROBE_UNVERIFIED="0"

run_cmd_short_timeout() {
	if type timeout >/dev/null 2>&1 && timeout 1 true >/dev/null 2>&1; then
		timeout 3 "$@"
		return $?
	fi
	"$@"
}

parse_nslookup_answer() {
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

probe_dns_host_port() {
	pd_host="$1"
	pd_port="$2"
	if type python3 >/dev/null 2>&1; then
		python3 - "$pd_host" "$pd_port" <<'PY' 2>/dev/null || printf '0\n'
import os, socket, struct, sys
host, port = sys.argv[1], int(sys.argv[2])
def q(name):
    tx = os.urandom(2)
    lbl = b"".join(bytes((len(x),)) + x.encode("ascii") for x in name.split("."))
    pkt = tx + struct.pack("!HHHHH", 0x0100, 1, 0, 0, 0) + lbl + b"\x00\x00\x01\x00\x01"
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(1.5)
    try:
        s.sendto(pkt, (host, port))
        r, _ = s.recvfrom(2048)
        return len(r) >= 28 and r[:2] == tx and (r[2] & 0x80) != 0 and (r[3] & 0x0f) == 0 and int.from_bytes(r[6:8], "big") >= 1
    except OSError:
        return False
    finally:
        s.close()
print("1" if any(q(n) for n in ("www.google.com", "inside00.example.test", "www.qq.com")) else "0")
PY
		return 0
	fi
	if type dig >/dev/null 2>&1; then
		for qdom in www.qq.com inside00.example.test www.google.com; do
			dig_ans=$(run_cmd_short_timeout dig +time=2 +tries=1 +short -p "$pd_port" "@${pd_host}" "$qdom" A 2>/dev/null || true)
			if printf '%s\n' "$dig_ans" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' && ! printf '%s\n' "$dig_ans" | grep -qx '0.0.0.0'; then
				printf '1\n'
				return 0
			fi
		done
		printf '0\n'
		return 0
	fi
	if type nslookup >/dev/null 2>&1; then
		is_bb="0"
		has_type_flag="0"
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			is_bb="1"
			nslookup --help 2>&1 | grep -Fq -- '-type=' && has_type_flag="1"
		fi
		any_unver="0"
		for qdom in www.qq.com inside00.example.test www.google.com; do
			ns_rc=0
			if [ "$is_bb" = "1" ]; then
				if [ "$has_type_flag" = "1" ]; then
					ns_out=$(run_cmd_short_timeout nslookup -type=a "$qdom" "${pd_host}:${pd_port}" 2>&1) || ns_rc=$?
				else
					ns_out=$(run_cmd_short_timeout nslookup "$qdom" "${pd_host}:${pd_port}" 2>&1) || ns_rc=$?
				fi
			else
				ns_out=$(run_cmd_short_timeout nslookup "-port=${pd_port}" -timeout=2 -retry=1 "$qdom" "$pd_host" 2>&1) || ns_rc=$?
			fi
			verdict=$(parse_nslookup_answer "$ns_out" "$pd_host" "$pd_port" "$ns_rc" | tr -d '\r\n ')
			if [ "$verdict" = "1" ]; then
				printf '1\n'
				return 0
			elif [ "$verdict" = "unverified" ]; then
				any_unver="1"
			fi
		done
		if [ "$any_unver" = "1" ]; then
			printf 'unverified\n'
		else
			printf '0\n'
		fi
		return 0
	fi
	printf 'unverified\n'
}

probe_restored_dns_7913() {
	RESTORE_DNS_PROBE_UNVERIFIED="0"
	p79_res=$(probe_dns_host_port "127.0.0.1" "7913" | tr -d '\r\n ')
	if [ "$p79_res" = "1" ]; then
		return 0
	elif [ "$p79_res" = "unverified" ]; then
		RESTORE_DNS_PROBE_UNVERIFIED="1"
		return 1
	fi
	return 1
}

detect_installer_dns_frontend() {
	INST_FRONT_HOST="127.0.0.1"
	INST_FRONT_PORT="53"
	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! is_elf_file "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shost=$(sed -n 's/.*--listen-address=\([0-9.][0-9.]*\).*/\1/p' "$svc_bin" 2>/dev/null | head -n 1)
		[ -n "$sp" ] && INST_FRONT_PORT="$sp"
		[ -n "$shost" ] && INST_FRONT_HOST="$shost"
	else
		cfg_port=""
		for dcf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf /jffs/configs/dnsmasq.conf.add; do
			[ -r "$dcf" ] || continue
			cp_val=$(sed -n 's/^[ \t]*port[ \t]*=[ \t]*\([0-9][0-9]*\).*/\1/p' "$dcf" 2>/dev/null | tail -n 1)
			[ -n "$cp_val" ] && cfg_port="$cp_val"
		done
		if [ -n "$cfg_port" ]; then
			INST_FRONT_PORT="$cfg_port"
		else
			for pdir in /proc/[0-9]*; do
				[ -r "$pdir/comm" ] || continue
				[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
				pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
				pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
				if [ -n "$pp" ]; then
					INST_FRONT_PORT="$pp"
					break
				fi
			done
		fi
	fi
	[ -n "${MR_PROBE_FRONT_HOST:-}" ] && INST_FRONT_HOST="$MR_PROBE_FRONT_HOST"
	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && INST_FRONT_PORT="$MR_PROBE_FRONT_PORT"
}

restart_and_verify_direct_dns() {
	INST_DNS_RESTORE_RESULT="failed"
	detect_installer_dns_frontend
	need_live="0"
	if is_elf_file /koolshare/merlinray/bin/xray || is_elf_file "$DIR/bin/xray" || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ] || [ "${MR_ENFORCE_NET_PROBE:-0}" = "1" ]; then
		need_live="1"
	fi
	if [ "$INST_FRONT_PORT" = "0" ]; then
		service restart_dnsmasq >/dev/null 2>&1 || return 1
		dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
		INST_DNS_RESTORE_RESULT="unverified"
		return 0
	fi
	r_try=1
	while [ "$r_try" -le 3 ]; do
		svc_rc=0
		service restart_dnsmasq >/dev/null 2>&1 || svc_rc=$?
		if [ "$svc_rc" -eq 0 ]; then
			if [ "$need_live" = "0" ]; then
				dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
				INST_DNS_RESTORE_RESULT="restored"
				return 0
			fi
			detect_installer_dns_frontend
			w_i=0
			while [ "$w_i" -lt 5 ]; do
				udp_host_port_listening "$INST_FRONT_HOST" "$INST_FRONT_PORT" && break
				sleep 0.1 2>/dev/null || sleep 1
				w_i=$((w_i + 1))
			done
			if udp_host_port_listening "$INST_FRONT_HOST" "$INST_FRONT_PORT"; then
				fp_res=$(probe_dns_host_port "$INST_FRONT_HOST" "$INST_FRONT_PORT" | tr -d '\r\n ')
				if [ "$fp_res" = "1" ]; then
					dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
					INST_DNS_RESTORE_RESULT="restored"
					return 0
				elif [ "$fp_res" = "unverified" ]; then
					dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
					INST_DNS_RESTORE_RESULT="unverified"
					return 0
				fi
			fi
		fi
		if [ "$r_try" -lt 3 ]; then
			sleep 0.25 2>/dev/null || sleep 1
		fi
		r_try=$((r_try + 1))
	done
	dbus set mr_dns_restore_failed="1" >/dev/null 2>&1 || true
	INST_DNS_RESTORE_RESULT="failed"
	return 1
}

restored_script_is_unsafe_legacy() {
	[ "${PREV_VER:-}" = "1.0.0" ] && return 0
	[ -f /koolshare/scripts/mr_config.sh ] || return 0
	ka_word="kill""all"
	grep -Eq "(^|[ 	;&|])${ka_word}[ 	]" /koolshare/scripts/mr_config.sh 2>/dev/null && return 0
	grep -Fq 'socks5://' /koolshare/scripts/mr_config.sh 2>/dev/null && return 0
	return 1
}

verify_restored_service() {
	rt_try=0
	while [ "$rt_try" -lt 3 ]; do
		has_xray="0"
		has_cdns="0"
		bin_elf="0"
		for pdir in /proc/[0-9]*; do
			[ -r "$pdir/cmdline" ] || continue
			ppid=${pdir#/proc/}
			[ "$ppid" = "$$" ] && continue
			if [ -r "$pdir/stat" ]; then
				pst=$(sed 's/^.*)//' "$pdir/stat" 2>/dev/null | awk '{print $1}')
				[ "$pst" = "Z" ] && continue
			fi
			pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
			parg0=$(awk 'BEGIN{RS="\0"} NR==1{print; exit}' "$pdir/cmdline" 2>/dev/null || true)
			case "$pcmd" in
				*"/koolshare/merlinray/bin/xray"*|*"/koolshare/merlinray/xray.json"*)
					has_xray="1"
					case "$parg0" in *xray) is_elf_file "$parg0" && bin_elf="1" ;; esac
					;;
				*"/koolshare/merlinray/bin/chinadns-ng"*|*"/koolshare/merlinray/rules/"*)
					has_cdns="1"
					case "$parg0" in *chinadns-ng) is_elf_file "$parg0" && bin_elf="1" ;; esac
					;;
			esac
		done
		if [ -f /koolshare/merlinray/bin/chinadns-ng ] && is_elf_file /koolshare/merlinray/bin/chinadns-ng; then
			bin_elf="1"
		fi
		if [ "$has_xray" = "1" ] && [ "$has_cdns" = "1" ]; then
			if [ "$bin_elf" = "1" ] || [ "${MR_ENFORCE_PORT_CHECK:-0}" = "1" ]; then
				if tcp_port_listening 3333 && tcp_port_listening 23456 && udp_port_listening 7913; then
					probe_restored_dns_7913 && return 0
				fi
			else
				return 0
			fi
		fi
		rt_try=$((rt_try + 1))
		[ "$rt_try" -lt 3 ] && sleep 1
	done
	return 1
}

revoke_unhealthy_rollback_takeover() {
	rb_tag="$1"
	pause_previous_merlinray_daemons
	for setname in mr_whitelist mr_blacklist mr_gfwlist mr_chnroute; do
		ipset destroy "$setname" >/dev/null 2>&1 || true
	done
	rm -f /jffs/configs/dnsmasq.d/merlinray.conf /koolshare/init.d/S99merlinray.sh >/dev/null 2>&1 || true
	for hk in /jffs/scripts/wan-start /jffs/scripts/nat-start /jffs/scripts/dnsmasq.postconf; do
		[ -f "$hk" ] && sed -i '/MERLINRAY_HOOK/d' "$hk" 2>/dev/null || true
	done
	if type cru >/dev/null 2>&1; then
		cru d mr_watchdog >/dev/null 2>&1 || true
		cru d mr_sub_sync >/dev/null 2>&1 || true
	fi
	dbus set mr_enable="0"
	if restart_and_verify_direct_dns; then
		[ -n "$rb_tag" ] && dbus set mr_rollback_reason="$rb_tag"
		if [ "$INST_DNS_RESTORE_RESULT" = "unverified" ]; then
			echo_date "已撤销未恢复旧版的 DNS 接管与 NAT 规则，完成 dnsmasq 重启与端口监听核验，节点与订阅配置完整保留。"
		else
			echo_date "已撤销未恢复旧版的 DNS 接管与 NAT 规则，路由器已退回原厂直连 DNS，节点与订阅配置均完整保留。"
		fi
	else
		DNS_RESTORE_FAILED="1"
		if [ -n "$rb_tag" ]; then
			dbus set mr_rollback_reason="${rb_tag}:dns_restore_failed"
		else
			dbus set mr_rollback_reason="dns_restore_failed"
		fi
		echo_date "已撤销未恢复旧版的 DNS 接管与 NAT 规则（节点与订阅配置完整保留），但 dnsmasq 重启或直连 DNS 恢复失败！"
	fi
}

rollback_and_fail() {
	reason="$1"
	echo_date "安装事务失败：${reason}"
	pause_previous_merlinray_daemons

	if [ "$HAD_PREV_INSTALL" = "1" ] && [ "$BACKUP_VERIFIED" = "1" ]; then
		echo_date "正在从已核验快照回滚恢复上一版 MerlinV2Ray (v${PREV_VER:-unknown})..."
		stage_dir="/koolshare/.merlinray_restore.$$"
		rm -rf "$stage_dir" >/dev/null 2>&1 || true
		mkdir -p "$stage_dir" || {
			KEEP_BACKUP_ON_EXIT="1"
			echo_date "创建同分区回滚暂存目录失败，保留现有 /koolshare/merlinray 与备份快照。"
			exit_install 1
		}
		if [ -d "$BACKUP_DIR/merlinray" ]; then
			cp -R "$BACKUP_DIR/merlinray/." "$stage_dir/" 2>/dev/null || {
				rm -rf "$stage_dir" >/dev/null 2>&1 || true
				KEEP_BACKUP_ON_EXIT="1"
				echo_date "写入回滚暂存目录失败，保留现有 /koolshare/merlinray 与备份快照。"
				exit_install 1
			}
		fi
		if ! verify_staged_merlinray_restore "$stage_dir"; then
			rm -rf "$stage_dir" >/dev/null 2>&1 || true
			KEEP_BACKUP_ON_EXIT="1"
			echo_date "回滚暂存区 SHA-256 核验未通过，拒绝破坏现有 /koolshare/merlinray。"
			exit_install 1
		fi

		old_broken="/koolshare/.merlinray_failed.$$"
		rm -rf "$old_broken" >/dev/null 2>&1 || true
		if [ -d /koolshare/merlinray ]; then
			mv /koolshare/merlinray "$old_broken" || {
				rm -rf "$stage_dir" >/dev/null 2>&1 || true
				KEEP_BACKUP_ON_EXIT="1"
				exit_install 1
			}
		fi
		if ! mv "$stage_dir" /koolshare/merlinray; then
			[ -d "$old_broken" ] && mv "$old_broken" /koolshare/merlinray >/dev/null 2>&1 || true
			KEEP_BACKUP_ON_EXIT="1"
			exit_install 1
		fi
		rm -rf "$old_broken" >/dev/null 2>&1 || true

		for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh uninstall_merlinray.sh; do
			if [ -f "$BACKUP_DIR/scripts/$s" ]; then
				cp -f "$BACKUP_DIR/scripts/$s" "/koolshare/scripts/$s" && chmod 0755 "/koolshare/scripts/$s" || KEEP_BACKUP_ON_EXIT="1"
			else
				rm -f "/koolshare/scripts/$s" >/dev/null 2>&1 || true
			fi
		done
		[ -f "$BACKUP_DIR/webs/Module_merlinray.asp" ] && cp -f "$BACKUP_DIR/webs/Module_merlinray.asp" /koolshare/webs/Module_merlinray.asp || true
		[ -f "$BACKUP_DIR/res/merlinray.css" ] && cp -f "$BACKUP_DIR/res/merlinray.css" /koolshare/res/merlinray.css || true
		[ -f "$BACKUP_DIR/res/icon-merlinray.png" ] && cp -f "$BACKUP_DIR/res/icon-merlinray.png" /koolshare/res/icon-merlinray.png || true

		if [ -n "$PREV_VER" ]; then
			dbus set mr_version="$PREV_VER"
			dbus set softcenter_module_merlinray_version="$PREV_VER"
		fi
		if [ "$WAS_ENABLED" = "1" ] && [ -x /koolshare/scripts/mr_config.sh ]; then
			if restored_script_is_unsafe_legacy; then
				echo_date "检测到上一版 v${PREV_VER:-unknown} 启动脚本含旧版全局停进程或 socks5 参数，跳过旧脚本启动以保护同机共存进程与直连网络..."
				revoke_unhealthy_rollback_takeover "legacy_dns_unhealthy:${PREV_VER:-unknown}"
			else
				dbus set mr_enable="1"
				RESTORE_DNS_PROBE_UNVERIFIED="0"
				if /bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1 && verify_restored_service; then
					dbus remove mr_rollback_reason >/dev/null 2>&1 || true
					echo_date "已核验回滚后的 v${PREV_VER:-unknown} 进程、监听端口与本地 7913 DNS 解析均正常。"
				elif [ "$RESTORE_DNS_PROBE_UNVERIFIED" = "1" ]; then
					echo_date "当前环境缺少 7913 端口探测工具，无法确认旧版 v${PREV_VER:-unknown} DNS 服务状态，已安全撤销接管以保护直连..."
					revoke_unhealthy_rollback_takeover "unverified_dns_7913:${PREV_VER:-unknown}"
				else
					echo_date "回滚后的旧版 v${PREV_VER:-unknown} DNS 服务或监听未就绪，正在撤销透明代理与 DNS 接管以保护局域网直连..."
					revoke_unhealthy_rollback_takeover "legacy_dns_unhealthy:${PREV_VER:-unknown}"
				fi
			fi
		fi
	elif [ "$HAD_PREV_INSTALL" = "0" ]; then
		rm -rf /koolshare/merlinray
		rm -f /koolshare/scripts/mr_base.sh \
		      /koolshare/scripts/mr_sub.sh \
		      /koolshare/scripts/mr_config.sh \
		      /koolshare/scripts/mr_status.sh \
		      /koolshare/scripts/mr_update.sh \
		      /koolshare/scripts/uninstall_merlinray.sh \
		      /koolshare/webs/Module_merlinray.asp \
		      /koolshare/res/merlinray.css \
		      /koolshare/res/icon-merlinray.png
	else
		KEEP_BACKUP_ON_EXIT="1"
		echo_date "未持有完整备份校验标记，已跳过目录清理以保护用户原有节点与配置。"
	fi
	exit_install 1
}

install_file() {
	src="$1"
	dst="$2"
	mode="$3"
	[ -s "$src" ] || rollback_and_fail "安装包缺失文件 ${src}"
	src_sha=$(calc_sha256_file "$src") || rollback_and_fail "读取源文件摘要失败 ${src}"
	cp -f "$src" "$dst" || rollback_and_fail "复制文件失败 ${dst}"
	chmod "$mode" "$dst" || rollback_and_fail "设置文件权限失败 ${dst}"
	dst_sha=$(calc_sha256_file "$dst") || rollback_and_fail "读取目标文件摘要失败 ${dst}"
	[ "$src_sha" = "$dst_sha" ] || rollback_and_fail "写入摘要校验不一致 ${dst}"
	if [ "$mode" = "0755" ] && [ ! -x "$dst" ]; then
		rollback_and_fail "可执行权限校验失败 ${dst}"
	fi
}

get_model
check_platform_gate
detect_skin
echo_date "检测到机型：${MODEL:-ASUS}（${UNAME_M} / Linux ${KVER} / 皮肤 ${UI_TYPE}），平台校验通过。"
check_jffs_space

WAS_ENABLED=$(dbus get mr_enable 2>/dev/null)
backup_existing_install

if [ "$HAD_PREV_INSTALL" = "1" ]; then
	echo_date "升级前安全停用旧版 MerlinV2Ray 专属进程（不触碰其他插件与共享目录程序）..."
	pause_previous_merlinray_daemons
fi

mkdir -p /koolshare/scripts /koolshare/webs /koolshare/res /koolshare/merlinray/bin /koolshare/merlinray/rules /tmp/upload || rollback_and_fail "创建插件私有目录失败"

# Private binary directory (/koolshare/merlinray/bin): never overwrites /koolshare/bin shared binaries
install_file "$DIR/bin/xray" /koolshare/merlinray/bin/xray 0755
install_file "$DIR/bin/chinadns-ng" /koolshare/merlinray/bin/chinadns-ng 0755

install_file "$DIR/version" /koolshare/merlinray/version 0644
install_file "$DIR/.arch" /koolshare/merlinray/.arch 0644
install_file "$DIR/rules/gfwlist.txt" /koolshare/merlinray/rules/gfwlist.txt 0644
install_file "$DIR/rules/chnroute.txt" /koolshare/merlinray/rules/chnroute.txt 0644

for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh; do
	install_file "$DIR/scripts/$s" "/koolshare/scripts/$s" 0755
done
install_file "$DIR/uninstall.sh" /koolshare/scripts/uninstall_merlinray.sh 0755

install_file "$DIR/webs/Module_merlinray.asp" /koolshare/webs/Module_merlinray.asp 0644
install_file "$DIR/res/merlinray.css" /koolshare/res/merlinray.css 0644
install_file "$DIR/res/icon-merlinray.png" /koolshare/res/icon-merlinray.png 0644

[ -z "$(dbus get mr_mode 2>/dev/null)" ] && dbus set mr_mode="gfw"
[ -z "$(dbus get mr_auto_sync 2>/dev/null)" ] && dbus set mr_auto_sync="1"
[ -z "$(dbus get mr_enable 2>/dev/null)" ] && dbus set mr_enable="0"

# Migrate v1.0.0 xray.json lacking 127.0.0.1:7914 dns-tunnel inbound even when currently disabled
if [ -s /koolshare/merlinray/xray.json ]; then
	if ! /bin/sh /koolshare/scripts/mr_sub.sh migrate_schema; then
		if [ "$WAS_ENABLED" = "1" ]; then
			rollback_and_fail "旧版 xray.json 迁移至 7914 DNS 隧道架构未通过"
		fi
	fi
fi

if [ "$WAS_ENABLED" = "1" ]; then
	echo_date "正在恢复启动 MerlinV2Ray 并校验 Xray、DNS 与 7914 隧道配置..."
	dbus set mr_enable="1"
	if ! /bin/sh /koolshare/scripts/mr_config.sh start; then
		rollback_and_fail "升级后服务启动或健康检查未通过"
	fi
fi

dbus set softcenter_module_merlinray_install="1"
dbus set softcenter_module_merlinray_name="merlinray"
dbus set softcenter_module_merlinray_title="MerlinV2Ray"
dbus set softcenter_module_merlinray_description="纯净无广告 V2Ray / Xray 透明代理 (VLESS Reality & VMess)"
dbus set softcenter_module_merlinray_home_url="Module_merlinray.asp"
dbus set softcenter_module_merlinray_version="${PLVER}"

dbus set mr_version="${PLVER}"
dbus set mr_arch="${PKG_ARCH}"
dbus set mr_skin="${UI_TYPE}"
dbus remove mr_rollback_reason >/dev/null 2>&1 || true
dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true

exit_install 0
