#!/bin/sh
# MerlinV2Ray clean uninstaller: restores original router network and removes only MerlinV2Ray-owned files

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

echo_date() {
	printf '【%s】: %s\n' "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')" "$*"
}

echo_date "开始卸载 MerlinV2Ray 并还原路由器网络规则..."

STOP_RC=0
if [ -x /koolshare/scripts/mr_config.sh ]; then
	/bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null 2>&1 || STOP_RC=$?
fi

rm -rf /koolshare/merlinray /tmp/merlinray_tx.lock
rm -f /var/run/merlinray_xray.live /tmp/merlinray_xray.live \
      /var/run/merlinray_xray.pid /var/run/merlinray_cdns.pid \
      /tmp/merlinray_xray.pid /tmp/merlinray_cdns.pid \
      /tmp/merlinray_front_wd_tries /tmp/merlinray_front_wd_ts \
      /tmp/merlinray_reload_backoff /tmp/merlinray_active_gen.hw \
      /tmp/merlinray_runtime_status.json \
      /tmp/merlinray_tx.flock /tmp/.merlinray_table_ver /tmp/.merlinray_leg_src_mig /tmp/.merlinray_xray_caps /var/lock/merlinray.lock
rm -f /koolshare/scripts/mr_base.sh \
      /koolshare/scripts/mr_sub.sh \
      /koolshare/scripts/mr_config.sh \
      /koolshare/scripts/mr_status.sh \
      /koolshare/scripts/mr_update.sh \
      /koolshare/init.d/S99merlinray.sh
rm -f /koolshare/webs/Module_merlinray.asp \
      /koolshare/res/merlinray.css \
      /koolshare/res/icon-merlinray.png \
      /koolshare/res/merlinray-release-pubkey.pem
rm -f /tmp/upload/mr_log.txt /tmp/upload/mr_status.json

for k in $(dbus list mr_ 2>/dev/null | cut -d '=' -f 1); do
	[ -n "$k" ] && dbus remove "$k" >/dev/null 2>&1
done

dbus remove softcenter_module_merlinray_install >/dev/null 2>&1
dbus remove softcenter_module_merlinray_name >/dev/null 2>&1
dbus remove softcenter_module_merlinray_title >/dev/null 2>&1
dbus remove softcenter_module_merlinray_description >/dev/null 2>&1
dbus remove softcenter_module_merlinray_home_url >/dev/null 2>&1
dbus remove softcenter_module_merlinray_version >/dev/null 2>&1
dbus remove softcenter_module_merlinray_md5 >/dev/null 2>&1

rm -f /koolshare/scripts/uninstall_merlinray.sh >/dev/null 2>&1

if [ "$STOP_RC" -eq 0 ]; then
	echo_date "MerlinV2Ray 已彻底卸载，其他插件共享程序未受影响，路由器已恢复原厂转发与 DNS 状态。"
else
	echo_date "MerlinV2Ray 文件与规则已卸载，但停用阶段 dnsmasq 重启返回异常，请检查路由器 DNS 服务状态！"
fi
echo "XU6J03M6"
exit "$STOP_RC"
