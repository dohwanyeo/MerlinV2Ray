## MerlinV2Ray v1.0.11 (Upgrade Full-Outbound Identity Hydration, Strict `v1:`/`u1:` Selection Gate, Verified DBus Transactional Commit & Split-Brain Guard, Kernel-Backed Transaction Lock Reclamation & Real-Time DNS Recovery Notice Sync)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.11** 终审加固版本（经大阪原生 ARM32/ARM64 双栈内核环境 168+ 组全量基线与对抗故障实测通过，历史版本 `v1.0.0` 至 `v1.0.10` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.11 核心修复与加固

1. **升级与迁移阶段完整节点标识补齐及纯显示摘要切换拦截（`P1 · 1`）**：`install.sh` 与 `mr_sub.sh migrate_schema` / `hydrate_meta` 在升级保留既有 `nodes.tsv` 与合规 `7914` `xray.json`（含启用与停用状态）时立即从真实出站配置重新计算 `mr_node_list_ver`（`v1:<16-hex>`）及每行 `uid`（`u1:<16-hex>`），覆盖服务器地址、端口、加密方式、密钥及传输层参数；彻底移除 `Module_merlinray.asp` 与 `mr_sub.sh` 中的 `s1:`/`m1:` 显示字段回退分支，无可靠版本时面板暂停节点行切换并提示先同步节点表，后端严格拒绝仅含显示字段的切换请求。
2. **关键 DBus 状态写入读回校验、失败原子回滚与同步前运行配置交叉校对（`P1 · 2`）**：`mr_base.sh` 与 `mr_sub.sh` 对 `mr_active_node`、`mr_active_host`、`mr_active_name`、`mr_active_fp`、`mr_active_rot_fp`、`mr_prior_other_fps` 及列表元数据执行退出码与读回一致性核验；任一键写入失败立即回滚 `xray.json` 与全部已改状态键并返回非零退出码，杜绝伪造成功日志。`refresh_nodes_from_sources` 同步前校对 `mr_active_node`、`mr_active_fp` 与当前校验通过的 `xray.json` 出站定义，失步时以真实生效连接为准保持不回跳，且 `sh/install.sh --doctor` 新增 `ACTIVE_NODE_MATCH` 检出失步故障。
3. **内核 `flock` 事务互斥与残留空锁目录即时自愈（`P1 · 3`）**：`mr_with_tx_lock` 结合内核级 `/tmp/merlinray_tx.flock` 与原子 `pid` 落盘，在后台守护进程启动子壳中显式关闭锁文件描述符；当遇到残留无属主空目录 `/tmp/merlinray_tx.lock` 或已退出进程 `pid` 时立即安全回收，确保 `mr_config.sh stop` 毫秒级正常停用代理并恢复直连 DNS。
4. **本地主 DNS 恢复后的面板横幅实时同步（`P2 · 1`）**：`Module_merlinray.asp` 将运行态探测结果实时回写前端状态模型并重绘 `#mr_reselect_notice`，外部修复 `dnsmasq` 后首次打开页面或点击“检测连通性”均立即清除“本地主 DNS 恢复失败”横幅并准确保留待重选合规节点提示。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)（v1.0.11 DOI: [`10.5281/zenodo.25415302`](https://doi.org/10.5281/zenodo.25415302)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.13 ~ 7.26 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.26 MiB`, `7,614,899 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.16 MiB`, `7,504,966 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.26 MiB`, `7,614,892 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.26 MiB`, `7,614,892 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.16 MiB`, `7,504,969 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.16 MiB`, `7,504,967 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.13 MiB`, `6,432,556 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
