## MerlinV2Ray v1.0.4 (Coexistence-Safe `1.0.0` Rollback Guard, Direct-DNS Split Diagnosis, Port `7913` Fallback & Deterministic Packaging)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.4** 稳定性与确定性收官版本（经真实 ARM32/ARM64 双栈内核环境 25 组原生及对抗场景实测通过，历史版本 `v1.0.0`、`v1.0.1`、`v1.0.2` 与 `v1.0.3` 归档原样保留，发布工作流拒绝覆盖既有同名版本标签）：

### v1.0.4 核心修复与加固

1. **损包回滚至 `1.0.0` 时同机其他插件 `xray` 共存保护**：`plugin/merlinray/install.sh` 在回滚恢复旧版前先检查旧版启动脚本特征，识别到历史 `1.0.0`（或含按进程名停止命令及 `socks5://` 参数的旧启动脚本）时，直接跳过旧版 `mr_config.sh start`，保留全部已恢复文件与用户配置，由新安装器按 `/proc` 路径归属安全撤除本插件的 DNS 与 NAT 接管并恢复宽带直连，确保同机其他插件独立运行的 `xray` 进程与监听端口零受扰。
2. **直连 DNS 单独失效纳入 `--doctor` 降级判定**：`sh/install.sh --doctor` 新增 `ROUTING_MODE` 输出字段；在 `gfw` 与 `chn` 等依赖宽带直连解析的分流模式下，若 `DNS_DIRECT_OK=0`（即使受信隧道 `DNS_TRUST_OK=1` 且 `UPSTREAM_OK=1`），立即返回 `HEALTH_STATE=degraded_direct_dns` 与 `HEALTHY=0`（非零退出码），并在 `BOOK.md` 同步约束禁止因宽带直连 DNS 故障重装离线包或清空 `nodes.tsv`。
3. **无 Python 环境直测 `127.0.0.1:7913` 端口**：废除无 `python3` 时查询本机默认 `53` 端口顶替 `7913` 端口的旧兜底逻辑；改为通过 `dig -p 7913`、BusyBox `nslookup 127.0.0.1:7913` 或 BIND `nslookup -port=7913` 直接向 `7913` 端口发起解析并核验返回头中的端口标识；当精简环境缺少任何可指定端口的探测工具时，`--doctor` 诚实输出 `DNS_TRUST_OK=unverified` 与 `HEALTH_STATE=unverified_probe`，回滚校验同样按安全退回直连处理。
4. **确定性离线打包与标签清单逐字节硬对齐**：仓库锁定完整 `3,847` 条 `chnroute.txt` 与 `4,489` 条 `gfwlist.txt` 规则快照，`scripts/build_packages.sh` 统一归一化文件时间戳、排序归档成员并启用 `gzip -n -9` 无时间戳压缩；`.github/workflows/ci-release.yml` 在发布标签前强制校验 `dist/version.json` 与仓库 `data/release_manifest.json` 全部 7 项字节长度及 SHA-256 完全一致。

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

- `merlinray_hnd_v8.tar.gz` (`7.24 MiB`, `7,590,044 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.13 MiB`, `7,480,214 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.24 MiB`, `7,590,037 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.24 MiB`, `7,590,038 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.13 MiB`, `7,480,218 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.13 MiB`, `7,480,215 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.11 MiB`, `6,408,121 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
