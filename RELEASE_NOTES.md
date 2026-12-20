## MerlinV2Ray v1.0.13 (Watchdog and Stop Serialized Under One Transaction Lock, Live-Connection Record Repair Without Restarting Xray, Fail-Closed Node-Table Version Commit, Sequenced Panel Refresh & Bounded Lock Cleanup Deadline)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.13** 终审加固版本。本版修复 `v1.0.12` 独立终审指出的 3 项 P1 与 3 项 P2 问题，并把独立终审方新增的 29 组故障场景全部改为带断言的回归用例（同一条 TCP 连接持续回显、Xray PID 不变、实际出口节点三项分开断言）。大阪原生 ARM32/ARM64 双栈隔离环境共 **245 组**独立命名场景（212 组既有回归 + 1 组 `v1.0.12` 升级路径 + 29 组独立终审场景 + 3 组自有对照）一次连续跑完；五道自动化门禁及第四道门禁内的 **27 项** BusyBox `ash` 故障注入断言单列统计，不计入场景总数。历史版本 `v1.0.0` 至 `v1.0.12` 归档原样保留。

### v1.0.13 核心修复

1. **停用与巡检重叠时代理不再重新接管（`P1 · 1`）**：`mr_config.sh` 的定时巡检 `watchdog` 与开机网络钩子 `nat` 改为和 `start`、`stop`、`reload` 共用同一把事务锁，进锁后重新读取启用开关；`stop` 第一步就把 `mr_enable` 写为 0，排队中的巡检拿到锁后直接退出。
2. **磁盘配置或活动记录落后时巡检不再重启 Xray（`P1 · 2`）**：守护进程存活且端口正常、仅磁盘 `xray.json` 或 DBus 活动记录与已加载摘要不一致时，巡检先用已加载摘要唯一匹配节点行，只修复落后记录并复查健康，不再热重载，已建立的 TCP 连接保持不断。真实进程退出时仍按原流程自愈。
3. **磁盘与活动记录同时回退时不再切回旧节点（`P1 · 3`）**：定时同步与巡检两条后台路径统一先以运行中的 Xray 和已加载摘要为准，修复落后的磁盘配置与六项 DBus 活动记录；运行摘要无法唯一确认且磁盘与活动记录互相冲突时保持现有连接并提示冲突。用户主动点选、订阅下架与停机迁移的原有规则不变。
4. **面板请求失败或乱序时不再高亮错误节点（`P2 · 1`）**：状态请求与节点表请求各带序号，迟到的回调直接丢弃；节点表读取失败时撤除高亮并禁用按钮；状态端报告的活动节点、列表版本与行数任一不一致时不高亮、不允许切换；未被用户改动的启用开关随路由器状态同步，保存时不再提交过期的 1。
5. **版本键持续写入失败时不再发布新旧混搭的节点表（`P2 · 2`）**：`mr_commit_node_table_dbus` 先读回确认旧版本标识已清空，清不掉就停止发布新列表与计数并保留上一份完整快照，日志如实说明；`mr_status.sh` 新增按 `nodes.tsv` 计算的权威版本 `table_ver`，面板发现与缓存版本不符即禁用选择，后端二次核验保持不变。
6. **清理残留锁目录持续失败时遵守 30 秒上限（`P2 · 3`）**：`mr_with_tx_lock` 的所有重试路径（含清理失败）共用同一单调时钟截止时间，超时即报错退出并回收本次临时文件与文件锁句柄；短时 I/O 故障恢复后仍可正常取锁，存活持锁者不会被清理。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)（v1.0.13 DOI: [`10.5281/zenodo.25441803`](https://doi.org/10.5281/zenodo.25441803)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.14 ~ 7.27 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.27 MiB`, `7,620,414 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.16 MiB`, `7,510,499 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.27 MiB`, `7,620,404 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.27 MiB`, `7,620,404 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.16 MiB`, `7,510,503 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.16 MiB`, `7,510,500 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.14 MiB`, `6,438,140 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
