## MerlinV2Ray v1.0.3 (Verified Legacy Rollback Direct-DNS Guard, 3-Layer Split `--doctor` & Native ARM Kernel Suite)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.3** 可靠性加固版本（经真实 ARM32/ARM64 双栈内核环境 21 组全场景实测通过，历史版本 `v1.0.0`、`v1.0.1` 与 `v1.0.2` 归档原样保留）：

### v1.0.3 核心修复与加固

1. **跨版本回滚独立 DNS 验活与自动退回直连保护**：`install.sh` 在异常回滚恢复旧版并调用旧启动脚本后，新增跨版本独立验活（不强求 `1.0.0` 不存在的 `7914` 端口，独立核验专属 `xray` 与 `chinadns-ng` 进程存活、TCP `3333/23456` 与 UDP `7913` 监听，以及一次面向 `127.0.0.1:7913` 的可控域名解析）。若回滚目标自身存在历史缺陷未能拉起本地 DNS（如 `v1.0.0` 的 `socks5://` 参数问题），安装器立即自动撤除 `merlinray.conf`（`no-resolv`）与 `MERLINRAY` NAT 链并重启 `dnsmasq` 恢复宽带原厂直连 DNS，将 `mr_enable` 置 `0`、记录 `mr_rollback_reason`，同时 100% 保留用户原有 `nodes.tsv` 节点与订阅设置。
2. **`--doctor` 三层分项健康诊断（消除上游失联盲区）**：`sh/install.sh --doctor` 在保留原有本地进程、端口与配置摘要字段基础上，新增 `LOCAL_HEALTHY`（本地进程、端口与 `7914` 摘要）、`DNS_DIRECT_OK`（运营商直连 DNS 解析）、`DNS_TRUST_OK`（经 `7913 -> 7914` 隧道的受信解析）、`UPSTREAM_OK`（经本地 `23456` SOCKS5 的上游连通探测）与 `HEALTH_STATE`（`healthy` / `degraded_upstream` / `local_fault` / `disabled`）。远端节点失联时明确输出 `LOCAL_HEALTHY=1`、`HEALTH_STATE=degraded_upstream`、`HEALTHY=0`，并在 `BOOK.md` 锁死禁止因短时上游抖动反复重装或清空用户节点。
3. **第 4 道门禁扩容至 13 项故障注入与原生 ARM 回归**：`tests/sandbox_ash_e2e.sh` 新增“启用态真实 `v1.0.0` 损包升级回滚自动撤除 `no-resolv` 恢复直连”与“`--doctor` 上游失联三层分项判定”两条硬回归断言。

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

### 7 大平台离线安装包（单包 `6.11 ~ 7.24 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.24 MiB`, `7,587,515 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.13 MiB`, `7,478,825 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.24 MiB`, `7,587,508 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.24 MiB`, `7,587,508 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.13 MiB`, `7,478,824 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.13 MiB`, `7,478,827 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.11 MiB`, `6,407,251 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
