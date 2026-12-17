#!/bin/sh
# MerlinV2Ray transactional installer (private binary isolation + automatic upgrade rollback)

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MODULE="merlinray"
PLVER=$(sed -n '1p' "$DIR/version" 2>/dev/null | tr -d '\r\n ')
[ -z "$PLVER" ] && PLVER="1.0.1"
PKG_ARCH=$(sed -n '1p' "$DIR/.arch" 2>/dev/null | tr -d '\r\n ')
BACKUP_DIR="/tmp/mr_install_bak.$$"
HAD_PREV_INSTALL="0"
PREV_VER=""
WAS_ENABLED="0"

echo_date() {
	printf '【%s】: %s\n' "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')" "$*"
}

exit_install() {
	code="$1"
	rm -rf "/tmp/$MODULE" "$BACKUP_DIR" >/dev/null 2>&1 || true
	if [ "$code" = "0" ]; then
		echo_date "MerlinV2Ray v${PLVER} (${PKG_ARCH}) 安装完成！"
	else
		echo_date "MerlinV2Ray 安装中止（错误码：${code}），路由器原有环境已保持安全。"
	fi
	echo "XU6J03M6"
	exit "$code"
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
		echo_date "未检测到软件中心环境（缺少 /koolshare 或 /usr/bin/skipd），无法安装。"
		exit_install 1
	fi
	UNAME_M=$(uname -m 2>/dev/null)
	KVER=$(uname -r 2>/dev/null | awk -F '.' '{print $1"."$2}')
	case "$PKG_ARCH" in
		arm)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "2.6" ] || {
				echo_date "平台不匹配：arm 包要求 armv7l + Linux 2.6，当前为 ${UNAME_M} + ${KVER}"
				exit_install 1
			}
			;;
		hnd)
			case "$UNAME_M" in armv7l|aarch64) ;; *) echo_date "架构不匹配：${UNAME_M}"; exit_install 1 ;; esac
			case "$KVER" in 4.1|4.19) ;; *) echo_date "内核不匹配：hnd 包要求 4.1/4.19，当前 ${KVER}"; exit_install 1 ;; esac
			;;
		hnd_v8)
			[ "$UNAME_M" = "aarch64" ] || { echo_date "64位 hnd_v8 包要求 aarch64，当前 ${UNAME_M}（请改用 hnd 包）"; exit_install 1; }
			case "$KVER" in 4.1|4.19) ;; *) echo_date "内核不匹配：hnd_v8 要求 4.1/4.19，当前 ${KVER}"; exit_install 1 ;; esac
			;;
		qca)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "4.4" ] || {
				echo_date "平台不匹配：qca 包要求 armv7l + Linux 4.4，当前 ${UNAME_M} + ${KVER}"
				exit_install 1
			}
			;;
		mtk)
			[ "$UNAME_M" = "aarch64" ] && [ "$KVER" = "5.4" ] || {
				echo_date "平台不匹配：mtk 包要求 aarch64 + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
				exit_install 1
			}
			;;
		ipq32)
			[ "$UNAME_M" = "armv7l" ] && [ "$KVER" = "5.4" ] || {
				echo_date "平台不匹配：ipq32 包要求 armv7l + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
				exit_install 1
			}
			;;
		ipq64)
			[ "$UNAME_M" = "aarch64" ] && [ "$KVER" = "5.4" ] || {
				echo_date "平台不匹配：ipq64 包要求 aarch64 + Linux 5.4，当前 ${UNAME_M} + ${KVER}"
				exit_install 1
			}
			;;
		*)
			echo_date "未知安装包架构标识：${PKG_ARCH}"
			exit_install 1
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
			echo_date "JFFS 分区可用空间不足：当前有效可用 ${EFF_AVAIL}KB，安全安装需 ${MIN_REQ}KB。"
			exit_install 1
		fi
		echo_date "JFFS 空间预检通过：可用 ${JFFS_AVAIL}KB，安装包解压占用约 ${NEED_KB}KB。"
	fi
}

backup_existing_install() {
	if [ "$(dbus get softcenter_module_merlinray_install 2>/dev/null)" = "1" ] && [ -d /koolshare/merlinray ]; then
		HAD_PREV_INSTALL="1"
		PREV_VER=$(dbus get mr_version 2>/dev/null)
		mkdir -p "$BACKUP_DIR/scripts" "$BACKUP_DIR/webs" "$BACKUP_DIR/res" || exit_install 1
		cp -R /koolshare/merlinray "$BACKUP_DIR/merlinray" 2>/dev/null || true
		for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh uninstall_merlinray.sh; do
			[ -f "/koolshare/scripts/$s" ] && cp -f "/koolshare/scripts/$s" "$BACKUP_DIR/scripts/$s" 2>/dev/null || true
		done
		[ -f /koolshare/webs/Module_merlinray.asp ] && cp -f /koolshare/webs/Module_merlinray.asp "$BACKUP_DIR/webs/Module_merlinray.asp" 2>/dev/null || true
		[ -f /koolshare/res/merlinray.css ] && cp -f /koolshare/res/merlinray.css "$BACKUP_DIR/res/merlinray.css" 2>/dev/null || true
		[ -f /koolshare/res/icon-merlinray.png ] && cp -f /koolshare/res/icon-merlinray.png "$BACKUP_DIR/res/icon-merlinray.png" 2>/dev/null || true
	fi
}

rollback_and_fail() {
	reason="$1"
	echo_date "安装事务失败：${reason}"
	if [ "$HAD_PREV_INSTALL" = "1" ] && [ -d "$BACKUP_DIR/merlinray" ]; then
		echo_date "正在回滚恢复上一版 MerlinV2Ray (v${PREV_VER:-unknown})..."
		rm -rf /koolshare/merlinray
		cp -R "$BACKUP_DIR/merlinray" /koolshare/merlinray 2>/dev/null || true
		for s in mr_base.sh mr_sub.sh mr_config.sh mr_status.sh mr_update.sh uninstall_merlinray.sh; do
			if [ -f "$BACKUP_DIR/scripts/$s" ]; then
				cp -f "$BACKUP_DIR/scripts/$s" "/koolshare/scripts/$s" 2>/dev/null || true
				chmod 0755 "/koolshare/scripts/$s" 2>/dev/null || true
			fi
		done
		[ -f "$BACKUP_DIR/webs/Module_merlinray.asp" ] && cp -f "$BACKUP_DIR/webs/Module_merlinray.asp" /koolshare/webs/Module_merlinray.asp 2>/dev/null || true
		[ -f "$BACKUP_DIR/res/merlinray.css" ] && cp -f "$BACKUP_DIR/res/merlinray.css" /koolshare/res/merlinray.css 2>/dev/null || true
		[ -f "$BACKUP_DIR/res/icon-merlinray.png" ] && cp -f "$BACKUP_DIR/res/icon-merlinray.png" /koolshare/res/icon-merlinray.png 2>/dev/null || true
		if [ -n "$PREV_VER" ]; then
			dbus set mr_version="$PREV_VER"
			dbus set softcenter_module_merlinray_version="$PREV_VER"
		fi
		if [ "$WAS_ENABLED" = "1" ] && [ -x /koolshare/scripts/mr_config.sh ]; then
			dbus set mr_enable="1"
			/bin/sh /koolshare/scripts/mr_config.sh start >/dev/null 2>&1 || dbus set mr_enable="0"
		fi
	else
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
	fi
	exit_install 1
}

install_file() {
	src="$1"
	dst="$2"
	mode="$3"
	[ -s "$src" ] || rollback_and_fail "安装包缺失文件 ${src}"
	cp -f "$src" "$dst" || rollback_and_fail "复制文件失败 ${dst}"
	chmod "$mode" "$dst" || rollback_and_fail "设置文件权限失败 ${dst}"
	[ -s "$dst" ] || rollback_and_fail "写入校验失败 ${dst}"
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

if [ "$WAS_ENABLED" = "1" ] && [ -x /koolshare/scripts/mr_config.sh ]; then
	echo_date "升级前暂停运行中的 MerlinV2Ray 实例（保留现有订阅与节点配置）..."
	/bin/sh /koolshare/scripts/mr_config.sh stop_keep_flag >/dev/null 2>&1 || true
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

if [ "$WAS_ENABLED" = "1" ]; then
	echo_date "正在恢复启动 MerlinV2Ray 并校验 Xray 与 DNS 双进程..."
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

exit_install 0
