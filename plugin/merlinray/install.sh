#!/bin/sh
# MerlinV2Ray transactional installer (verified pre-mutation backup + staged restore + schema migration)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MODULE="merlinray"
PLVER=$(sed -n '1p' "$DIR/version" 2>/dev/null | tr -d '\r\n ')
[ -z "$PLVER" ] && PLVER="1.0.15"
PKG_ARCH=$(sed -n '1p' "$DIR/.arch" 2>/dev/null | tr -d '\r\n ')
BACKUP_DIR="/tmp/mr_install_bak.$$"
HAD_PREV_INSTALL="0"
BACKUP_VERIFIED="0"
KEEP_BACKUP_ON_EXIT="0"
DNS_RESTORE_FAILED="0"
PREV_VER=""
WAS_ENABLED="0"

MR_OPT_REPORT="0"
MR_OPT_NO_REPORT="0"
MR_FAIL_STEP_CODE="INSTALL_ABORT"
MR_FAIL_REASON_RAW=""

mr_step_self_help() {
	case "$1" in
		JFFS_SPACE_LOW) printf '%s\n' "请清理 /jffs 分区冗余日志或旧残留包，确保剩余空间不少于 15 MiB 后重试。" ;;
		PLATFORM_ABI_MISMATCH) printf '%s\n' "请对照路由器 CPU 架构与内核版本选择匹配的七平台离线安装包。" ;;
		NO_KOOLSHARE_ENV) printf '%s\n' "请确认路由器已刷入带 /koolshare 软件中心与 skipd 的改版固件。" ;;
		SIGNATURE_OR_SHA_FAIL) printf '%s\n' "请核对下载源连通性与离线包 SHA-256 摘要完整性后重试。" ;;
		*) printf '%s\n' "可在路由器 SSH 运行 --doctor 查看脱敏自检状态。" ;;
	esac
}

mr_sanitize_err_norm() {
	printf '%s' "$1" | tr '\r\n\t"\\' '     ' | sed -E \
		-e 's#(vmess|vless|ss|trojan|hysteria2?)://[^ ]+#<URI>#gi' \
		-e 's#Bearer[[:space:]]+[A-Za-z0-9._~+/=-]+#<TOKEN>#gi' \
		-e 's#[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}#<UUID>#g' \
		-e 's#https?://[^ ]+#<URL>#gi' \
		-e 's#([0-9]{1,3}\.){3}[0-9]{1,3}#<IPV4>#g' \
		-e 's#([0-9a-fA-F]{0,4}:){2,}[0-9a-fA-F:]+#<IPV6>#g' \
		-e 's#[A-Za-z0-9._-]+\.(com|net|org|io|ai|now|dev|top|xyz|cn|uk|jp|de|us|info|biz|me|sh|app|store|cloud|edu|gov)#<DOMAIN>#gi' \
		| cut -c1-150
}

mr_maybe_report_failure() {
	mr_sc="$1"
	mr_ec="$2"
	mr_raw="$3"
	mr_ver="$4"
	mr_plat="$5"
	[ "${MR_OPT_NO_REPORT:-0}" = "1" ] && return 0
	[ -n "${V2RAY_DOMAIN:-}" ] && return 0
	[ "${MR_NONINTERACTIVE:-0}" = "1" ] && return 0
	if [ "${MV2R_NO_REPORT:-0}" = "1" ] && [ "${MR_OPT_REPORT:-0}" != "1" ]; then
		return 0
	fi

	if [ -n "${MR_TEST_TTY_IN:-}" ] && [ -n "${MR_TEST_TTY_OUT:-}" ]; then
		[ "${MR_TEST_ISATTY:-1}" = "1" ] || return 0
		mr_tty_in="${MR_TEST_TTY_IN}"
		mr_tty_out="${MR_TEST_TTY_OUT}"
	else
		[ -t 0 ] && [ -t 1 ] || return 0
		( : </dev/tty ) 2>/dev/null && ( : >/dev/tty ) 2>/dev/null || return 0
		mr_tty_in="/dev/tty"
		mr_tty_out="/dev/tty"
	fi

	mr_arch_now=$(uname -m 2>/dev/null || echo unknown)
	[ -n "$mr_plat" ] || mr_plat="router"
	[ -n "$mr_ver" ] || mr_ver="1.0.15"
	mr_norm=$(mr_sanitize_err_norm "$mr_raw")
	[ -n "$mr_norm" ] || mr_norm="ERR_INSTALL_ABORT"

	mr_payload=$(printf '{"schema_version":"1.0","project":"merlinv2ray","version":"%s","platform_or_distro":"%s","arch":"%s","step_code":"%s","error_class":"%s","error_line_normalized":"%s"}' \
		"$mr_ver" "$mr_plat" "$mr_arch_now" "$mr_sc" "$mr_ec" "$mr_norm")

	{
		printf '\n[本地自救提示] %s\n' "$(mr_step_self_help "$mr_sc")"
		printf '[待上报 8 字段脱敏 JSON 原文]\n%s\n' "$mr_payload"
		printf '是否匿名上报上述 8 字段错误码以协助改进兼容性？(默认 N) [y/N]: '
	} >>"$mr_tty_out" 2>/dev/null || return 0

	mr_tmo="${MR_REPORT_TIMEOUT_SEC:-20}"
	mr_ans="N"
	if ( printf '\n' | read -r -t 1 _mr_p ) 2>/dev/null; then
		IFS= read -r -t "$mr_tmo" mr_ans <"$mr_tty_in" 2>/dev/null || mr_ans="N"
	elif command -v timeout >/dev/null 2>&1; then
		mr_ans=$(timeout "$mr_tmo" sh -c 'IFS= read -r a && printf "%s" "$a"' <"$mr_tty_in" 2>/dev/null || printf 'N')
	else
		IFS= read -r mr_ans <"$mr_tty_in" 2>/dev/null || mr_ans="N"
	fi
	case "$mr_ans" in
		y|Y)
			mr_ep="${MERLINV2RAY_REPORT_URL:-https://merlinv2ray.com/api/report}"
			if command -v curl >/dev/null 2>&1; then
				curl -4fsSL --connect-timeout 4 --max-time 5 -X POST \
					-H "Content-Type: application/json" \
					--data-binary "$mr_payload" \
					"$mr_ep" >/dev/null 2>&1 || true
			fi
			;;
	esac
	return 0
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--report) MR_OPT_REPORT="1"; shift ;;
		--no-report) MR_OPT_NO_REPORT="1"; shift ;;
		*) shift ;;
	esac
done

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
		mr_maybe_report_failure "${MR_FAIL_STEP_CODE:-INSTALL_ABORT}" "INSTALL_ABORT" "${MR_FAIL_REASON_RAW:-install_aborted}" "${PLVER:-1.0.15}" "${PKG_ARCH:-router}"
	fi
	echo "XU6J03M6"
	exit "$code"
}

abort_pre_mutation() {
	MR_FAIL_REASON_RAW="$1"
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
		backup_one_file /koolshare/res/merlinray-release-pubkey.pem "res/merlinray-release-pubkey.pem" || abort_pre_mutation "备份公钥文件失败"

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
	if [ -f /jffs/configs/dnsmasq.d/merlinray.conf ] || grep -q "MERLINRAY_HOOK" /jffs/scripts/dnsmasq.postconf 2>/dev/null; then
		rm -f /jffs/configs/dnsmasq.d/merlinray.conf
		[ -f /jffs/scripts/dnsmasq.postconf ] && sed -i '/MERLINRAY_HOOK/d' /jffs/scripts/dnsmasq.postconf 2>/dev/null || true
		service restart_dnsmasq >/dev/null 2>&1 || true
	fi
	rm -f /var/run/merlinray_xray.live /tmp/merlinray_xray.live /tmp/merlinray_reload_backoff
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

v6only_inodes_inst() {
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

v6wild_covers_ipv4_inst() {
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
		vw_out=$(run_cmd_short_timeout dig +time=1 +tries=1 -p "$vw_port" "@${vw_host}" "www.qq.com" A 2>&1 || true)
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
			vw_out=$(run_cmd_short_timeout nslookup "www.qq.com" "${vw_host}:${vw_port}" 2>&1 || true)
		else
			vw_out=$(run_cmd_short_timeout nslookup "-port=${vw_port}" -timeout=1 -retry=1 "www.qq.com" "$vw_host" 2>&1 || true)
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

udp_host_port_listening() {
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
			v6o_list=$(v6only_inodes_inst 2>/dev/null || true)
			if awk -v p=":${hex}" -v v6o=" ${v6o_list} " '
				NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" {
					if (index(v6o, " " $10 " ") == 0) { found=1; exit }
				}
				END { exit(found ? 0 : 1) }' /proc/net/udp6 2>/dev/null; then
				def_v6o="0"
				if [ -r /proc/sys/net/ipv6/bindv6only ]; then
					[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
				fi
				if [ "$def_v6o" != "1" ] && [ "$(v6wild_covers_ipv4_inst "$uh_port" "$uh_host" | tr -d '\r\n ')" = "1" ]; then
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

inst_fresh_nonce() {
	n_hex=""
	if [ -r /dev/urandom ] && type od >/dev/null 2>&1; then
		n_hex=$(dd if=/dev/urandom bs=1 count=4 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \t\r\n')
	fi
	[ -n "$n_hex" ] || n_hex="$$$(date +%S 2>/dev/null || echo 0)"
	printf '%s\n' "$n_hex"
}

probe_dns_one_inst() {
	pdo_host="$1"
	pdo_port="$2"
	pdo_qname="$3"
	if type dig >/dev/null 2>&1; then
		dig_ans=$(run_cmd_short_timeout dig +time=2 +tries=1 +short -p "$pdo_port" "@${pdo_host}" "$pdo_qname" A 2>/dev/null || true)
		if printf '%s\n' "$dig_ans" | awk '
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
		ns_rc=0
		if nslookup --help 2>&1 | grep -qi 'busybox'; then
			if nslookup --help 2>&1 | grep -Fq -- '-type='; then
				ns_out=$(run_cmd_short_timeout nslookup -type=a "$pdo_qname" "${pdo_host}:${pdo_port}" 2>&1) || ns_rc=$?
			else
				ns_out=$(run_cmd_short_timeout nslookup "$pdo_qname" "${pdo_host}:${pdo_port}" 2>&1) || ns_rc=$?
			fi
		else
			ns_out=$(run_cmd_short_timeout nslookup "-port=${pdo_port}" -timeout=2 -retry=1 "$pdo_qname" "$pdo_host" 2>&1) || ns_rc=$?
		fi
		parse_nslookup_answer "$ns_out" "$pdo_host" "$pdo_port" "$ns_rc"
		return 0
	fi
	printf 'unverified\n'
}

probe_dns_host_port() {
	pd_host="$1"
	pd_port="$2"
	any_unver="0"
	for qdom in www.qq.com inside00.example.test www.google.com; do
		verdict=$(probe_dns_one_inst "$pd_host" "$pd_port" "$qdom" | tr -d '\r\n ')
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

list_udp_port_owners_inst() {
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
		v6o_list=$(v6only_inodes_inst 2>/dev/null || true)
		def_v6o="0"
		v6w_dual="0"
		if [ -r /proc/sys/net/ipv6/bindv6only ]; then
			[ "$(tr -d '\r\n ' </proc/sys/net/ipv6/bindv6only 2>/dev/null)" = "1" ] && def_v6o="1"
		fi
		if [ "$def_v6o" != "1" ] && awk -v p=":${lupo_hex}" -v v6o=" ${v6o_list} " 'NR > 1 && toupper($2) == ("00000000000000000000000000000000" p) && $10 != "0" && index(v6o, " " $10 " ") == 0 {found=1; exit} END {exit(found ? 0 : 1)}' /proc/net/udp6 2>/dev/null; then
			v6w_dual=$(v6wild_covers_ipv4_inst "$lupo_port" "127.0.0.1" | tr -d '\r\n ')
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
			if [ "$(readlink "$fd" 2>/dev/null || true)" = "socket:[${sino}]" ]; then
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

endpoint_owner_for_host_inst() {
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

dnsmasq_gens_for_hosts_inst() {
	dgh_port="$1"
	dgh_hosts="$2"
	[ -n "$dgh_hosts" ] || return 0
	dgh_rows=$(list_udp_port_owners_inst "$dgh_port" || true)
	[ -n "$dgh_rows" ] || return 0
	dgh_out=""
	for fh in $dgh_hosts; do
		mrow=$(endpoint_owner_for_host_inst "$fh" "$dgh_rows")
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

detect_installer_dns_frontend() {
	INST_FRONT_HOST="127.0.0.1"
	INST_FRONT_HOSTS="127.0.0.1"
	INST_MANAGED_FRONT_HOSTS=""
	INST_CUSTOM_FRONT_HOSTS=""
	INST_FRONT_CUSTOM="0"
	INST_FRONT_PORT=""
	found_hosts=""
	svc_bin=$(command -v service 2>/dev/null || true)
	if [ -n "$svc_bin" ] && [ -r "$svc_bin" ] && ! is_elf_file "$svc_bin" && grep -q 'dnsmasq' "$svc_bin" 2>/dev/null; then
		sp=$(sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' "$svc_bin" 2>/dev/null | tail -n 1)
		shosts=$(awk '{
			line = $0
			while (match(line, /--listen-address=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
				print substr(line, RSTART + 17, RLENGTH - 17)
				line = substr(line, RSTART + RLENGTH)
			}
		}' "$svc_bin" 2>/dev/null || true)
		[ -n "$sp" ] && INST_FRONT_PORT="$sp"
		[ -n "$shosts" ] && found_hosts="$shosts"
	fi
	extra_cfgs=""
	for pdir in /proc/[0-9]*; do
		[ -r "$pdir/comm" ] || continue
		[ "$(tr -d '\r\n ' <"$pdir/comm" 2>/dev/null)" = "dnsmasq" ] || continue
		pcmd=$(tr '\000' ' ' <"$pdir/cmdline" 2>/dev/null || true)
		case "$pcmd" in *"/state/dnsmasq"*|*"--conf-file=/dev/null"*) continue ;; esac
		if [ -z "$INST_FRONT_PORT" ]; then
			pp=$(printf '%s\n' "$pcmd" | sed -n 's/.*--port=\([0-9][0-9]*\).*/\1/p' | tail -n 1)
			[ -n "$pp" ] && INST_FRONT_PORT="$pp"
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
	if [ -z "$INST_FRONT_PORT" ]; then
		if [ "$cfg_port" = "0" ]; then
			INST_FRONT_PORT="0"
			INST_FRONT_CUSTOM="1"
		elif [ -n "$cfg_port" ]; then
			INST_FRONT_PORT="$cfg_port"
		else
			INST_FRONT_PORT="53"
		fi
	fi
	[ -z "$found_hosts" ] && [ -n "$cfg_hosts" ] && found_hosts="$cfg_hosts"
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
	[ -n "${MR_PROBE_FRONT_PORT:-}" ] && INST_FRONT_PORT="$MR_PROBE_FRONT_PORT"
	lan_ip=$(nvram get lan_ipaddr 2>/dev/null | awk '{print $1}' || true)
	bound_dnsmasq_hosts=""
	wildcard_bound="0"
	owner_rows=""
	if [ "$INST_FRONT_PORT" != "0" ]; then
		owner_rows=$(list_udp_port_owners_inst "$INST_FRONT_PORT" || true)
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
			done <<EOF_IOWN
$owner_rows
EOF_IOWN
		fi
	fi

	if [ -n "${MR_PROBE_FRONT_HOST:-}" ]; then
		INST_FRONT_HOST="$MR_PROBE_FRONT_HOST"
		INST_FRONT_HOSTS="$MR_PROBE_FRONT_HOST"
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
			INST_FRONT_HOSTS="$dedup_hosts"
			INST_FRONT_HOST="${primary_host:-127.0.0.1}"
		fi
	fi

	if [ "$INST_FRONT_PORT" != "0" ]; then
		for fh in $INST_FRONT_HOSTS; do
			mrow=$(endpoint_owner_for_host_inst "$fh" "$owner_rows")
			if [ -z "$mrow" ]; then
				INST_MANAGED_FRONT_HOSTS="${INST_MANAGED_FRONT_HOSTS:+$INST_MANAGED_FRONT_HOSTS }$fh"
			else
				m_comm=$(printf '%s' "$mrow" | cut -d '|' -f 4)
				if [ "$m_comm" = "dnsmasq" ]; then
					INST_MANAGED_FRONT_HOSTS="${INST_MANAGED_FRONT_HOSTS:+$INST_MANAGED_FRONT_HOSTS }$fh"
				else
					INST_CUSTOM_FRONT_HOSTS="${INST_CUSTOM_FRONT_HOSTS:+$INST_CUSTOM_FRONT_HOSTS }$fh"
				fi
			fi
		done
		if [ -z "$INST_MANAGED_FRONT_HOSTS" ] && [ -n "$INST_CUSTOM_FRONT_HOSTS" ]; then
			INST_FRONT_CUSTOM="1"
		else
			INST_FRONT_CUSTOM="0"
			for mfh in $INST_MANAGED_FRONT_HOSTS; do
				INST_FRONT_HOST="$mfh"
				break
			done
		fi
	fi
}

probe_direct_dns_restored_inst() {
	if [ ! -f /jffs/configs/dnsmasq.d/merlinray.conf ]; then
		for active_cf in /etc/dnsmasq.conf /tmp/etc/dnsmasq.conf; do
			if [ -r "$active_cf" ] && grep -Eq '(merlinray\.conf|127\.0\.0\.1#7913)' "$active_cf" 2>/dev/null; then
				printf '0\n'
				return 0
			fi
		done
	fi
	probe_targets="${INST_MANAGED_FRONT_HOSTS:-$INST_FRONT_HOSTS}"
	nc=$(inst_fresh_nonce)
	for fh in $probe_targets; do
		if ! udp_host_port_listening "$fh" "$INST_FRONT_PORT"; then
			printf '0\n'
			return 0
		fi
		plain_ok="0"
		any_unver="0"
		for qd in "inside${nc}.example.test" "www.qq.com" "www.baidu.com"; do
			r=$(probe_dns_one_inst "$fh" "$INST_FRONT_PORT" "$qd" | tr -d '\r\n ')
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
			sr=$(probe_dns_one_inst "$fh" "$INST_FRONT_PORT" "$sqd" | tr -d '\r\n ')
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
				wr=$(probe_dns_one_inst "$wan_h" "$wan_p" "$sqd" | tr -d '\r\n ')
				if [ "$wr" = "1" ]; then
					printf '0\n'
					return 0
				fi
			done
		fi
	done
	printf '1\n'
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
	if [ "$INST_FRONT_CUSTOM" = "1" ]; then
		dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
		INST_DNS_RESTORE_RESULT="custom_preserved"
		return 0
	fi
	r_try=1
	while [ "$r_try" -le 3 ]; do
		pre_gens=""
		if [ "$need_live" = "1" ]; then
			pre_gens=$(dnsmasq_gens_for_hosts_inst "$INST_FRONT_PORT" "${INST_MANAGED_FRONT_HOSTS:-$INST_FRONT_HOSTS}" || true)
		fi
		svc_rc=0
		service restart_dnsmasq >/dev/null 2>&1 || svc_rc=$?
		if [ "$svc_rc" -eq 0 ]; then
			if [ "$need_live" = "0" ]; then
				dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
				INST_DNS_RESTORE_RESULT="restored"
				return 0
			fi
			detect_installer_dns_frontend
			check_targets="${INST_MANAGED_FRONT_HOSTS:-$INST_FRONT_HOSTS}"
			w_i=0
			while [ "$w_i" -lt 6 ]; do
				all_up="1"
				for cfh in $check_targets; do
					if ! udp_host_port_listening "$cfh" "$INST_FRONT_PORT"; then
						all_up="0"
						break
					fi
				done
				[ "$all_up" = "1" ] && break
				sleep 0.1 2>/dev/null || sleep 1
				w_i=$((w_i + 1))
			done
			gen_stale="0"
			if [ -n "$pre_gens" ]; then
				post_gens=$(dnsmasq_gens_for_hosts_inst "$INST_FRONT_PORT" "$check_targets" || true)
				for og in $pre_gens; do
					case " $post_gens " in
						*" $og "*) gen_stale="1" ;;
					esac
				done
			fi
			if [ "$gen_stale" = "0" ] && udp_host_port_listening "$INST_FRONT_HOST" "$INST_FRONT_PORT"; then
				fp_res=$(probe_direct_dns_restored_inst | tr -d '\r\n ')
				if [ "$fp_res" = "1" ]; then
					dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
					INST_DNS_RESTORE_RESULT="restored"
					return 0
				elif [ "$fp_res" = "unverified" ]; then
					sleep 0.35 2>/dev/null || sleep 1
					still_up="1"
					for cfh in $check_targets; do
						if ! udp_host_port_listening "$cfh" "$INST_FRONT_PORT"; then
							still_up="0"
							break
						fi
					done
					if [ "$still_up" = "1" ]; then
						dbus remove mr_dns_restore_failed >/dev/null 2>&1 || true
						INST_DNS_RESTORE_RESULT="unverified"
						return 0
					fi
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

# B2: Inode-safe same-filesystem atomic file replacement:
# Write to dst.new.$$ -> chmod -> verify SHA-256 digest -> mv -f to dst so any running old process retains its old unlinked inode.
atomic_replace_verified() {
	arv_src="$1"
	arv_dst="$2"
	arv_mode="$3"
	[ -s "$arv_src" ] || { ARV_FAIL_STEP="missing_src"; return 1; }
	arv_src_sha=$(calc_sha256_file "$arv_src") || { ARV_FAIL_STEP="src_sha"; return 1; }
	arv_tmp="${arv_dst}.new.$$"
	rm -f "$arv_tmp" >/dev/null 2>&1 || true
	if ! cp -f "$arv_src" "$arv_tmp"; then
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="cp_tmp"
		return 1
	fi
	if ! chmod "$arv_mode" "$arv_tmp"; then
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="chmod_tmp"
		return 1
	fi
	arv_tmp_sha=$(calc_sha256_file "$arv_tmp") || {
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="tmp_sha"
		return 1
	}
	if [ "$arv_src_sha" != "$arv_tmp_sha" ]; then
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="sha_mismatch"
		return 1
	fi
	if [ "$arv_mode" = "0755" ] && [ ! -x "$arv_tmp" ]; then
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="exec_bit"
		return 1
	fi
	if ! mv -f "$arv_tmp" "$arv_dst"; then
		rm -f "$arv_tmp" >/dev/null 2>&1 || true
		ARV_FAIL_STEP="mv_dst"
		return 1
	fi
	arv_dst_sha=$(calc_sha256_file "$arv_dst") || { ARV_FAIL_STEP="dst_sha"; return 1; }
	[ "$arv_src_sha" = "$arv_dst_sha" ] || { ARV_FAIL_STEP="dst_sha_mismatch"; return 1; }
	if [ "$arv_mode" = "0755" ] && [ ! -x "$arv_dst" ]; then
		ARV_FAIL_STEP="dst_exec_bit"
		return 1
	fi
	return 0
}

rollback_and_fail() {
	reason="$1"
	MR_FAIL_REASON_RAW="$1"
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
				atomic_replace_verified "$BACKUP_DIR/scripts/$s" "/koolshare/scripts/$s" 0755 || KEEP_BACKUP_ON_EXIT="1"
			else
				rm -f "/koolshare/scripts/$s" >/dev/null 2>&1 || true
			fi
		done
		[ -f "$BACKUP_DIR/webs/Module_merlinray.asp" ] && { atomic_replace_verified "$BACKUP_DIR/webs/Module_merlinray.asp" /koolshare/webs/Module_merlinray.asp 0644 || KEEP_BACKUP_ON_EXIT="1"; } || true
		[ -f "$BACKUP_DIR/res/merlinray.css" ] && { atomic_replace_verified "$BACKUP_DIR/res/merlinray.css" /koolshare/res/merlinray.css 0644 || KEEP_BACKUP_ON_EXIT="1"; } || true
		[ -f "$BACKUP_DIR/res/icon-merlinray.png" ] && { atomic_replace_verified "$BACKUP_DIR/res/icon-merlinray.png" /koolshare/res/icon-merlinray.png 0644 || KEEP_BACKUP_ON_EXIT="1"; } || true
		if [ -f "$BACKUP_DIR/res/merlinray-release-pubkey.pem" ]; then
			atomic_replace_verified "$BACKUP_DIR/res/merlinray-release-pubkey.pem" /koolshare/res/merlinray-release-pubkey.pem 0644 || KEEP_BACKUP_ON_EXIT="1"
		else
			rm -f /koolshare/res/merlinray-release-pubkey.pem >/dev/null 2>&1 || true
		fi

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
		      /koolshare/res/icon-merlinray.png \
		      /koolshare/res/merlinray-release-pubkey.pem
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
	ARV_FAIL_STEP=""
	if ! atomic_replace_verified "$src" "$dst" "$mode"; then
		case "$ARV_FAIL_STEP" in
			missing_src) rollback_and_fail "安装包缺失文件 ${src}" ;;
			src_sha) rollback_and_fail "读取源文件摘要失败 ${src}" ;;
			cp_tmp) rollback_and_fail "写入暂存文件失败 ${dst}.new.$$" ;;
			chmod_tmp) rollback_and_fail "设置文件权限失败 ${dst}.new.$$" ;;
			tmp_sha|dst_sha) rollback_and_fail "读取目标文件摘要失败 ${dst}" ;;
			sha_mismatch|dst_sha_mismatch) rollback_and_fail "写入摘要校验不一致 ${dst}" ;;
			exec_bit|dst_exec_bit) rollback_and_fail "可执行权限校验失败 ${dst}" ;;
			mv_dst) rollback_and_fail "原子替换文件失败 ${dst}" ;;
			*) rollback_and_fail "安装文件失败 ${dst}" ;;
		esac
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
if [ -s "$DIR/res/release-pubkey.pem" ]; then
	install_file "$DIR/res/release-pubkey.pem" /koolshare/merlinray/release-pubkey.pem 0644
	install_file "$DIR/res/release-pubkey.pem" /koolshare/res/merlinray-release-pubkey.pem 0644
fi

[ -z "$(dbus get mr_mode 2>/dev/null)" ] && dbus set mr_mode="gfw"
[ -z "$(dbus get mr_auto_sync 2>/dev/null)" ] && dbus set mr_auto_sync="1"
[ -z "$(dbus get mr_enable 2>/dev/null)" ] && dbus set mr_enable="0"

# Clear any stale atomic active-state cache if upgrading from a legacy 1.0.0..1.0.13 release
case "$PREV_VER" in
	1.0.[0-9]|1.0.1[0-3])
		dbus remove mr_active_state >/dev/null 2>&1 || true
		rm -f /tmp/merlinray_active_gen.hw >/dev/null 2>&1 || true
		;;
esac

# Migrate legacy xray.json schema and hydrate v1:/u1: node-table identity digests even when currently disabled
if [ -s /koolshare/merlinray/xray.json ]; then
	if ! /bin/sh /koolshare/scripts/mr_sub.sh migrate_schema; then
		if [ "$WAS_ENABLED" = "1" ]; then
			rollback_and_fail "旧版 xray.json 迁移至 7914 DNS 隧道架构未通过"
		fi
	fi
elif [ -s /koolshare/merlinray/nodes.tsv ]; then
	if ! /bin/sh /koolshare/scripts/mr_sub.sh hydrate_meta; then
		if [ "$WAS_ENABLED" = "1" ]; then
			rollback_and_fail "旧版节点表完整性摘要迁移未通过"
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
dbus remove mr_wd_front_cooldown >/dev/null 2>&1 || true
rm -f /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts /tmp/merlinray_reload_backoff >/dev/null 2>&1 || true

exit_install 0
