## MerlinV2Ray v1.0.5 (Client DNS Frontend Health Probe, Ownership-Aware Watchdog Healing, Verified Direct-DNS Stop/Rollback & Strict Empty-Answer Rejection)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.5** 故障容错与诊断加固版本（经真实 ARM32/ARM64 双栈内核环境 41 组基线及对抗故障场景实测通过，历史版本 `v1.0.0`、`v1.0.1`、`v1.0.2`、`v1.0.3` 与 `v1.0.4` 归档原样保留，发布工作流拒绝覆盖既有同名版本标签）：

### v1.0.5 核心修复与加固

1. **客户端 DNS 入口（`dnsmasq`）在线探测与归属感知 Watchdog 自愈**：`sh/install.sh --doctor` 与 `plugin/merlinray/scripts/mr_base.sh` 新增路由器前端 DNS 端口与归属识别（`DNS_FRONT_PORT`、`DNS_FRONT_OWNER`、`DNS_FRONT_OK`）；当内部 `127.0.0.1:7913` 正常但前端 `dnsmasq` 停止监听或拒绝应答时，`--doctor` 立即输出 `DNS_FRONT_OK=0`、`HEALTH_STATE=degraded_dns_frontend` 与 `HEALTHY=0`（非零退出码）；`mr_config.sh watchdog` 仅在确认 `DNS_FRONT_OWNER=plugin`（存在本插件 `merlinray.conf` 与 `MERLINRAY_HOOK` 且前端端口未被 `AdGuardHome`/`SmartDNS` 等第三方进程或 `port=0` 接管）时执行最多连续 3 次有界重启与真查询验活。
2. **停用与回滚阶段直连 DNS 恢复真值校验**：废除 `mr_config.sh stop`、`teardown_dataplane` 与 `plugin/merlinray/install.sh` 回滚退让路径中对 `service restart_dnsmasq` 的静默忽略写法；改为最多 3 次有界重启，逐次校验返回码、前端 UDP 端口监听状态与真实 DNS 解析应答，仅在解析恢复后才输出“已恢复原厂直连 DNS”；若连续重试仍失败则写入 `mr_dns_restore_failed=1`、`mr_config.sh stop` 返回非零退出码、安装回滚在 `mr_rollback_reason` 追加 `:dns_restore_failed` 后缀且停用态 `--doctor` 报告 `HEALTH_STATE=dns_restore_failed`。
3. **无 Python 环境下 BusyBox `nslookup` 空应答拦截**：升级 `mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 的 `nslookup` 输出解析器，强制在 `Name:` 应答区之后匹配至少一条非 `0.0.0.0` 的合法 IPv4/IPv6 `Address` 记录，彻底拦截上游返回 `RCODE=0 (NOERROR)` 但 `ANCOUNT=0` 空答案时的误判放行。
4. **双站显式 `index.md` 发现入口与脚本别名对齐**：全部可索引页面除头部 `<link rel="alternate" type="text/markdown">` 外，在页脚显式提供可直读的 `index.md` 链接（`404` 与 `noindex` 别名页自动豁免避免死链），主站 Worker 同时支持 `/sh` 与 `/sh/install.sh` 双路径获取安装器，并在 `llms.txt` 中明确区分目录动态内容协商与静态 `index.md` 直读地址。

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

### 7 大平台离线安装包（单包 `6.12 ~ 7.24 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.24 MiB`, `7,595,442 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.14 MiB`, `7,485,120 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.24 MiB`, `7,595,435 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.24 MiB`, `7,595,435 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.14 MiB`, `7,485,124 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.14 MiB`, `7,485,121 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.12 MiB`, `6,412,956 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
