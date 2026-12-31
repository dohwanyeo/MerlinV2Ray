诊断显示当前 `/jffs` 剩余空间仅为 `{{free_mib}} MiB`（平台：`{{platform}}`），低于安装与原子回滚快照所需的最低 **`15 MiB`** 安全阈值。

请按以下步骤释放空间后重试：
1. SSH 登录路由器，运行 `df -h /jffs && du -sh /jffs/* /koolshare/* 2>/dev/null | sort -hr | head -n 15` 查看大文件占用。
2. 清理已停用旧插件残留包、历史系统日志或流量统计归档，确认 `/jffs` 可用空间不少于 `15 MiB` 后重新执行安装或升级。

空间预检说明见：https://merlinv2ray.com/

***
*自动回复，由维护者复核*
