## MerlinV2Ray v1.0.2 (7914 Schema Migration, Verified Staged Rollback, Fail-Open Watchdog & Zenodo DOIs)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.2** 系统可靠性加固与学术技术报告归档版本（历史版本 `v1.0.0` 与 `v1.0.1` 归档原样保留）：

### v1.0.2 核心修复与系统加固

1. **跨代升级 `7914` DNS 隧道配置自动迁移与已加载摘要对账**：升级与启动前自动校验 `xray.json` 是否具备 `127.0.0.1:7914`（`dns-tunnel` -> `proxy`）入站结构，旧版 `v1.0.0` 标准配置自动无感重建迁移，未知手工自定义配置安全备份至 `xray.json.pre_v102.bak` 并拒绝伪健康启动；新增 `mr_loaded_cfg_hash` 与内核 `/proc/net/{tcp,udp}` 端口监听核验，同订阅同步时若运行中进程加载摘要不一致亦强制热重载，`--doctor` 同步输出 `DISK_CFG_HAS_7914`、`LOADED_CFG_MATCH` 与 `PORTS_LISTENING`。
2. **变更前 SHA-256 清单锁死备份与同分区原子暂存回滚**：`install.sh` 在停用旧进程或写入 `/koolshare` 前先对全部既有文件计算 SHA-256 写入 `manifest.tsv`（`BACKUP_VERIFIED=1`），备份异常直接无损中止；回滚时先在同分区 `.merlinray_restore.$$` 完成全量摘要复核再原子切换目录，无核验备份时严禁清理用户配置目录；`mr_sub.sh` 全部暂存改至 `/koolshare/merlinray` 同分区内并逐步校验落盘摘要。
3. **数据面卸载与定时自愈解耦 + 每 2 分钟巡检防断网保护**：热重载失败时仅卸载 NAT 与 `no-resolv` 数据面，完整保留 `mr_sub_sync` 与新增的 `mr_watchdog`（每 2 分钟巡检）定时任务；启动后若任一守护进程意外崩溃，巡检单次自愈未过立即撤除 `no-resolv` 并重启 `dnsmasq` 恢复宽带直连 DNS，严格校验 `ipset`、`iptables` 与 `restart_dnsmasq` 返回码。
4. **零跨插件干扰**：从运行中的 `v1.0.0` 在线升级时不再调用旧版 `mr_config.sh`，仅按 `/proc/<pid>/cmdline` 精准停用 `/koolshare/merlinray/` 专属进程，同机其他插件运行中的共享 `/koolshare/bin/xray` 进程与文件毫发无损；检测到第三方代理链占用 `PREROUTING` 时仅提示冲突而不跨插件调用第三方停机脚本。
5. **QEMU 真回环与 11 项故障注入门禁 + 4 篇 Zenodo 永久 DOI 技术报告**：CI Gate 3 新增全部 7 个离线包在 QEMU 下的 `UDP :7913 -> TCP :7914` 真实域名解析回环测试；Gate 4 直接拉取真实已发版 `v1.0.0`/`v1.0.1` 归档完成跨代升级与 11 项故障注入回归。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray v1.0.2`)**：DOI [`10.5281/zenodo.25312427`](https://doi.org/10.5281/zenodo.25312427)（Concept DOI: [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.11 ~ 7.24 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.24 MiB`, `7,586,554 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.13 MiB`, `7,478,385 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.24 MiB`, `7,586,544 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.24 MiB`, `7,586,554 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.13 MiB`, `7,478,384 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.13 MiB`, `7,478,382 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.11 MiB`, `6,409,264 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
