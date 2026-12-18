## MerlinV2Ray v1.0.7 (Endpoint-Scoped Multi-DNS Ownership, Dual-Layer Strict TLS Policy Across All 7 Platforms, Watchdog Cooldown & Legacy Quarantine Split)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.7** 终审收官版本（经真实 ARM32/ARM64 双栈内核环境 67 组全量基线与交叉对抗场景实测通过，历史版本 `v1.0.0` 至 `v1.0.6` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.7 核心修复与加固

1. **同端口多地址 DNS 共存下的逐端点套接字归属与受管恢复（`P1 · 1`）**：重构 `mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 的前端入口归属判定，按“目标前端地址 + 端口 + 通配 `0.0.0.0`/`::` 覆盖关系”逐端点核对 `/proc/net/udp` 实际持有进程，拆分受管 `dnsmasq` 入口与第三方自定义入口。当同机另一内网地址运行独立 DNS 服务而主入口仍由 `dnsmasq` 持有时，停用、升级回滚与卸载三条路径均精确重载主 `dnsmasq` 并校验受管进程代次替换及“普通域名 + 随机防缓存原分流域名”双探针，同时保证同机独立 DNS 进程 PID 全程不变。
2. **全平台（含老款 `arm` `Xray v25.1.30`）双层封死降低 TLS 证书校验的节点（`P1 · 2`）**：在订阅/单链接解析层（`parse_single_uri`）与最终配置落盘/架构迁移校验层（`build_xray_config_from_tsv`、`mr_verify_xray_schema`、`migrate_xray_schema`、`sh/install.sh`）双处统一硬拒 `allowInsecure`、`insecure`、`skip-cert-verify` 等跳过证书校验设置，指定切换被拒或不存在的节点 ID 时直接拒绝并保留上一份可用配置，确保 `arm`（`Xray v25.1.30`）与其余 6 大平台（`Xray v26.11.9`）行为 100% 一致；`useSystemCA` / `mr_tls_system_ca=1` 系统根证书池信任保持独立可选。
3. **Watchdog 连续 3 次重启封顶、30 分钟受控冷却试探与 `--doctor` 预算重置（`P2 · 3`）**：同一故障周期内 `watchdog` 连续重启严格封顶 `3` 次（前 4 轮累计调用 `1, 2, 3, 3`）并进入默认 `1800s`（30 分钟）冷却保护窗口，冷却期内零重复调用防重启风暴，冷却期满仅放行单次受控试探；同时 `sh/install.sh --doctor`、`mr_status.sh` 与 `watchdog` 一旦实测 `DNS_FRONT_OK=1` 即刻清空重试计数以恢复下一次突发故障的完整 3 次自愈预算。
4. **回滚 `v1.0.0/1.0.1` 旧布局隔离态与当前版本文件缺失态分拆显示（`P2 · 4`）**：`sh/install.sh --doctor` 新增 `LEGACY_LAYOUT` 标识；当回滚至 `1.0.0/1.0.1` 且直连 DNS 已恢复正常（`DNS_FRONT_OK=1`）时单独输出 `HEALTH_STATE=legacy_disabled_dns_ok`（自动收清 `mr_rollback_reason` 尾部的 `:dns_restore_failed`），明确区分“直连 DNS 已恢复、旧版共享目录布局安全停用待升级”与当前版本私有文件损坏的 `local_fault`。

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

- `merlinray_hnd_v8.tar.gz` (`7.25 MiB`, `7,602,720 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.15 MiB`, `7,492,739 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.25 MiB`, `7,602,710 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.25 MiB`, `7,602,711 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.15 MiB`, `7,492,744 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.15 MiB`, `7,492,740 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.12 MiB`, `6,419,984 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
