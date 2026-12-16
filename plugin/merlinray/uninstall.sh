#!/bin/sh
# MerlinV2Ray clean uninstaller: restores original router network and removes all plugin files

[ -f /koolshare/scripts/base.sh ] && . /koolshare/scripts/base.sh

echo_date() {
	printf '【%s】: %s\n' "$(TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S')" "$*"
}

echo_date "开始卸载 MerlinV2Ray 并还原路由器网络规则..."

if [ -x /koolshare/scripts/mr_config.sh ]; then
	/bin/sh /koolshare/scripts/mr_config.sh stop >/dev/null 2>&1 || true
fi

if [ -f /koolshare/merlinray/.owned_xray ]; then
	rm -f /koolshare/bin/xray
fi
if [ -f /koolshare/merlinray/.owned_cdns ]; then
	rm -f /koolshare/bin/chinadns-ng
fi

rm -rf /koolshare/merlinray
rm -f /koolshare/scripts/mr_base.sh \
      /koolshare/scripts/mr_sub.sh \
      /koolshare/scripts/mr_config.sh \
      /koolshare/scripts/mr_status.sh \
      /koolshare/scripts/mr_update.sh \
      /koolshare/init.d/S99merlinray.sh
rm -f /koolshare/webs/Module_merlinray.asp \
      /koolshare/res/merlinray.css \
      /koolshare/res/icon-merlinray.png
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

echo_date "MerlinV2Ray 已彻底卸载，路由器已恢复原厂转发与 DNS 状态。"
echo "XU6J03M6"
exit 0
