## MerlinV2Ray v1.0.6 (Stale-Forwarder Detection on Stop/Rollback, 5-Mode LAN Listener Discovery, Strict 3-Call Watchdog Cap & Zero-Address Parity)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.6** 终审收官版本（经真实 ARM32/ARM64 双栈内核环境 54 组基线及对抗边界场景实测通过，历史版本 `v1.0.0` 至 `v1.0.5` 归档原样保留，发布工作流拒绝覆盖既有同名版本标签）：

### v1.0.6 核心修复与加固

1. **停用与回滚阶段旧 `dnsmasq` 转发残留真值核验（`P1 · A`）**：`mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 新增目标端口 `dnsmasq` 进程代数（`pid:starttime`）替换核验，以及“普通直连域名 + 随机防缓存原 `gfwlist` 分流域名对照宽带直连上游”双类探测；若固件服务重启命令返回 `0` 但未实际重载旧 `dnsmasq` 进程，导致原分流域名仍指向已停用的 `7913` 端口超时，停用与回滚立即判定恢复失败（返回非零、不提示已恢复直连，仍安装态下写入 `mr_dns_restore_failed=1` 并由 `--doctor` 报告 `HEALTH_STATE=dns_restore_failed`）。
2. **仅监听路由器 LAN 地址及五类监听形态完整识别（`P1 · B`）**：取消 `service` 脚本与配置文件的互斥分支，渐进提取 `service` 参数、`/etc/dnsmasq.conf`、`/tmp/etc/dnsmasq.conf`、`/jffs/configs/dnsmasq.conf.add` 及 `--conf-file` 中的 `listen-address=`，并结合 `/proc/net/udp` 中 `dnsmasq` 实际绑定的本地地址与 RFC1918 局域网归属扫描，完整覆盖“仅 LAN 监听、仅回环、通配 `0.0.0.0`/`::`、多地址、第三方自定义解析器”五种场景，健康 LAN 监听下 `watchdog` 零误重启。
3. **Watchdog 自愈上限落实到实际服务调用次数并统一清标（`P2 · C`）**：`mr_config.sh watchdog` 单轮服务重启预算设为 `1` 并在实际调用前扣减计数，确保同一连续故障周期最多请求 `3` 次 `service restart_dnsmasq`（杜绝内外层相乘累计 `9` 次），且启用态与停用态前端恢复后统一清理重试计数与过期的 `mr_dns_restore_failed` 标志。
4. **Python 与 BusyBox / `dig` 对零地址 `0.0.0.0` / `::` 判据对齐及三项运行边界收口（`P2 · D` + 运行边界）**：内嵌 Python DNS 校验器逐条解析应答区 `A` / `AAAA` RDATA，强制排除 `0.0.0.0` 与 `::`（与 BusyBox / `dig` 100% 同尺）；无端口探测工具环境下若前端连 UDP 监听套接字都不存在则直接判 `DNS_FRONT_OK=0` 并允许 `watchdog` 自愈；`mr_status.sh` 快速状态 JSON 同步输出 `DNS_FRONT_OK` 并在前端失联时标记 `degraded: true`；`mr_sub.sh` 在保持默认内置 Mozilla 根证书池的同时支持 `useSystemCA=1/true`（及 `mr_tls_system_ca=1`）原生信任系统或实验室私有 CA。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)（v1.0.2 DOI: [`10.5281/zenodo.25312427`](https://doi.org/10.5281/zenodo.25312427)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.12 ~ 7.25 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.25 MiB`, `7,600,165 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.14 MiB`, `7,490,217 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.25 MiB`, `7,600,154 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.25 MiB`, `7,600,155 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.14 MiB`, `7,490,221 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.14 MiB`, `7,490,218 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.12 MiB`, `6,417,567 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
