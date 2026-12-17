# Changelog

## [1.0.5] - 2026-12-17

- 新增路由器客户端 DNS 入口（`dnsmasq`）在线探测与归属识别（`DNS_FRONT_PORT`、`DNS_FRONT_OWNER`、`DNS_FRONT_OK`）：当内部 `7913` 正常但前端 `dnsmasq` 停摆时，`--doctor` 立即返回 `HEALTH_STATE=degraded_dns_frontend` 与非零退出码；`mr_config.sh watchdog` 仅在确认 `DNS_FRONT_OWNER=plugin` 时执行最多连续 3 次有界自愈重启，绝不抢占 `AdGuardHome`/`SmartDNS` 或 `port=0` 自定义解析服务。
- 废除停用（`mr_config.sh stop`）、数据面撤除（`teardown_dataplane`）与安装回滚退让阶段对 `service restart_dnsmasq` 的静默忽略写法：改为最多 3 次有界重启加前端 UDP 套接字监听与真 DNS 解析应答核验；持续失败时写入 `mr_dns_restore_failed=1`、返回非零退出码、在 `mr_rollback_reason` 追加 `:dns_restore_failed` 后缀并由停用态 `--doctor` 报告 `HEALTH_STATE=dns_restore_failed`，不再虚假提示已恢复直连。
- 加固无 Python 环境下 `nslookup` 输出解析器：要求在 `Name:` 应答区后匹配至少一条非 `0.0.0.0` 的合法 IPv4/IPv6 `Address` 记录，拦截 `NOERROR` 空答案（`ANCOUNT=0`）误判正常。
- 双站可索引页面页脚显式提供可直读的 `index.md` 入口（`404` 与 `noindex` 别名页自动豁免），主站 Worker 同时支持 `/sh` 与 `/sh/install.sh` 别名获取安装脚本。

## [1.0.4] - 2026-12-17

- 损包回滚至历史 `1.0.0` 时跳过旧版含全局按名杀进程命令的 `mr_config.sh start`，改由新安装器按 `/proc` 路径归属撤除接管并保护同机其他插件独立运行的 `xray` 进程。
- `--doctor` 新增 `ROUTING_MODE` 输出字段，在 `gfw` 与 `chn` 分流模式下将宽带直连 DNS 单独失效判定为 `HEALTH_STATE=degraded_direct_dns`（非零退出码）。
- 无 `python3` 环境废除默认 `53` 端口顶替探测，直接对 `127.0.0.1:7913` 发起端口级查询并校验返回头端口标识。
- 锁定 `3,847` 条 `chnroute.txt` 与 `4,489` 条 `gfwlist.txt` 快照，开启无时间戳确定性构建并在发布工作流强制校验 7 平台包 SHA-256 与仓库清单逐字节一致。

## [1.0.0] - 2026-12-16

- 发布 7 大华硕改版固件平台（`arm`、`hnd`、`hnd_v8`、`qca`、`mtk`、`ipq32`、`ipq64`）纯净版离线安装包（`merlinray_<platform>.tar.gz`，单包约 6 至 7 MiB，适配 15 MiB 小 JFFS 分区机型）。
- 内置裁剪版静态 `Xray v26.11.9` 单核心与 `chinadns-ng 2025.08.09`，纯 POSIX `awk` + `sh` 原生解析 `VLESS Reality`、`VMess` 与 `Shadowsocks` Base64 订阅及单节点链接，支持每 6 小时自动静默同步热重载。
- 彻底清零路由器管理面板外部网络请求与滚动广告，原生适配 `ASUSWRT`、`ROG`、`TUF`、`TS` 四套路由器皮肤，支持软件中心免改脚本直接上传离线包。
- 提供 `https://merlinv2ray.com/sh` 单行 SSH 自动识机型安装、订阅导入、健康体检（`--doctor`）与保配置历史版本回退（`--rollback`），附正规 `::ILANG::v5.0::ENGINEERING_BOOK`（`books/BOOK.md`）与 Agent Skill。
- 上线五道无真机自动化校验门禁（软件中心免拦契约门、网络规则对称门、`qemu-user-static` 三架构实跑门、真 BusyBox `ash` 全流程沙盒门与零私货扫描门）。
