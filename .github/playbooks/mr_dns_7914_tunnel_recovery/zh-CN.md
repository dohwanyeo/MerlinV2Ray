诊断定位到本地 `127.0.0.1:7914` DNS 分流链路异常（当前分流模式：`{{routing_mode}}`，表现：`{{symptom}}`）。

请按以下步骤核查：
1. 确认当前所选出站节点本身的 TLS 端口可从路由器 WAN 口正常握手连通，节点服务端系统时钟偏差小于 60 秒。
2. 在路由器 SSH 执行 `/koolshare/scripts/mr_status.sh probe` 查看看门狗退避计数与上游 DNS 响应耗时。

DNS 链路架构说明：https://merlinv2ray.com/

***
*自动回复，由维护者复核*
