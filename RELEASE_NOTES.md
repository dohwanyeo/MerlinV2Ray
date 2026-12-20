## MerlinV2Ray v1.0.12 (BusyBox `flock -n` Bounded Non-Blocking Wait Lock, Live Process & `mr_loaded_cfg_hash` Anti-Revert Guard, Persistent Reselect State Without Row-1 Fallback, Real-Time Read-Only Panel Table Sync, Atomic Node-Table DBus Commit & `?life=3` TCP DNS Session Retirement)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.12** 终审加固版本（经大阪原生 ARM32/ARM64 双栈隔离环境 **212 组**独立命名场景〔167 组既有基线回归 + 45 组本轮新增与复审对照场景〕全部实测通过；五道自动化门禁及其第四道门禁内的 **27 项** BusyBox `ash` 故障注入断言单列统计不重复计入；历史版本 `v1.0.0` 至 `v1.0.11` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.12 核心修复与加固

1. **梅林固件 BusyBox `flock` 全版本兼容与有界非阻塞互斥等待（`P1 · 1`）**：移除华硕梅林固件 BusyBox `1.25.1` 与 `1.36.1` `flock` 小程序（仅支持 `-s/-x/-n/-u`）拒绝的 `-w` 参数，改为在独立进程探测文件上核验 `flock -n` 能力后，于统一锁文件 `/tmp/merlinray_tx.flock` 与原子 `pid` 锁目录上基于 `/proc/uptime` 单调时钟执行 30 秒有界非阻塞轮询，并在 `mr_rpc_run` 补齐无 `flock` 回退守卫。残留无属主空锁目录的取锁回收耗时低于 `30 ms`（完整 `mr_config.sh stop` 含守护进程退出与 `dnsmasq` 重启探针全程约 `2 ~ 5 s`，两项耗时分开统计），覆盖 BusyBox `1.25.1`、BusyBox `1.36.1`、`util-linux` 与无 `flock` 四类环境的安装、同步、启动、停用与并发互斥。
2. **存活进程与 `mr_loaded_cfg_hash` 联合核验防止旧磁盘配置把连接切回旧节点（`P1 · 2`）**：`mr_sub.sh` 在磁盘 `xray.json` 与 DBus 活动节点身份不一致时，联合核对存活 `xray` PID 与已加载配置摘要 `mr_loaded_cfg_hash`；当运行态确认节点 B 正在承载真实流量而磁盘被恢复为旧节点 A 的合规 `xray.json` 时，定时同步保持节点 B 进程 PID 与流量归属不变并自动修复磁盘配置，无法唯一确认归属时拒绝自动改选或未授权启动。
3. **跨重启双持久化待重选状态与既有节点表禁首行默认接管（`P1 · 3`）**：在移除失效节点身份前先行落盘并读回校验 `/koolshare/merlinray/reselect_required` 与 DBus `mr_reselect_required=1`；即使单次 DBus 写失败也照常停用失效代理并恢复直连 DNS，后续同步、重启与直接执行 `mr_config.sh start` 均拒绝默认选定首行节点，仅在校验通过用户显式提交的节点选择后才清除待重选状态。
4. **已打开面板状态刷新与只读节点表实时联动（`P2 · 1`）**：`mr_status.sh` 同步返回列表版本、节点数与活动节点标识；当后台同步移除当前节点并停用代理后，旧页面点击“检测连通性”检出状态或版本变化时，在异步拉取最新节点摘要期间立即清除过期“当前使用”高亮并禁用旧行按钮，拉取完成后刷新只读节点表而完整保留用户未保存的订阅与模式输入。
5. **节点列表、计数与版本标识原子提交及部分失败自动锁止（`P2 · 2`）**：`mr_commit_node_table_dbus` 在写入 `mr_node_list` 与 `mr_node_count` 前先置空 `mr_node_list_ver`，仅当列表与计数读回校验全部通过后才写入新版 `v1:` 摘要；任一键写入失败即保持版本失效并锁定旧列表行按钮为“需先同步”，杜绝旧行列表配新版摘要。
6. **`ChinaDNS-NG` 可信 TCP 隧道 `?life=3` 空闲会话主动退役（`P2 · 3`）**：`mr_config.sh` 将 `7914` 上游连接参数收紧为 `-t tcp://127.0.0.1#7914?life=3`（3 秒内突发查询仍复用热连接，空闲达 3 秒以上在下一次查询前主动关闭旧套接字重连），消除远端上游 4 秒空闲关连接后 `4.06s` 窗口命中半关闭代理流导致的约 3 秒延迟；快上游 9 组断连边界对照与连续 4 轮 `noport_strict` 在 `2.5s` 单包截止下全部通过，同时 `3` 组 45 秒真实空闲快答套件与 `6` 组 `2.7s` 慢应答套件（每次预算前均等待上游真实断连，`5.5s` 预算 `6/6` 通过、`2.5s` 硬截止 `6/6` 按断言预期超时）全部通过。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)（v1.0.12 DOI: [`10.5281/zenodo.25431775`](https://doi.org/10.5281/zenodo.25431775)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.14 ~ 7.26 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.26 MiB`, `7,617,779 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.16 MiB`, `7,507,875 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.26 MiB`, `7,617,771 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.26 MiB`, `7,617,771 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.16 MiB`, `7,507,875 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.16 MiB`, `7,507,876 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.14 MiB`, `6,435,478 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
