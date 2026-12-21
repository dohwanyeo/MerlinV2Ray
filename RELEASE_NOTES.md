## MerlinV2Ray v1.0.14 (Single Process-Bound Live Record, Atomic Monotonic DBus State, RSA-2048 Signed Anti-Rollback Updates, LAN DNS/DoT/QUIC Data-Plane Guard & 7,776-Case Invariant Matrix)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.14** 架构收口版本。本版将运行时唯一权威身份收敛为 7 字段进程绑定记录 `/var/run/merlinray_xray.live`，将活动节点提交收敛为带单调代际号 `gen` 的单键 JSON `mr_active_state` 并以规范化指纹 `node_fp` 为主键，补齐局域网 `br0` `53` 劫持、白名单豁免 `853 (DoT)` 拦截、代理目标 `UDP 443 (QUIC)` 回落、看门狗 `4m..30m` 指数退避、OpenSSL `RSA-2048` 清单验签防降级及 14 个历史版本固定清单摘要核验；在大阪原生 ARM64 隔离环境跑通 **7,776 例**笛卡尔积不变量与冷态活性恢复矩阵零违例、五道自动化门禁、**32 组** BusyBox `ash` 沙盒故障回归、三命名空间真包数据面验证、`tests/control_state.sh` 与 `tests/panel_recovery.cjs`（**15 例**面板恢复单测）。历史版本 `v1.0.0` 至 `v1.0.13` 归档原样保留。

### v1.0.14 核心升级

1. **单一 7 字段进程绑定 `.live` 真相源、原子 `mr_active_state` 与 `node_fp` 主键（`S1` 至 `S4`、`S8a`）**：`mr_base.sh` 与 `mr_sub.sh` 以 `0600` 权限 `/var/run/merlinray_xray.live`（绑定 `pid`、`start_ticks`、`cfg_sha256`、`node_fp`、`name_sha256`、`mode`、`generation`）作为唯一运行真相，`mr_live_reconcile` 严格两态对齐派生缓存且绝不为修元数据重启存活隧道；DBus 活动状态经单键 JSON `mr_active_state` 加单调 `gen` 原子提交；纯 POSIX `awk` 递归多行 JSON 规范化器生成 `node_fp` 主键；订阅删改原节点时保持当前 Xray 连接不断流并置 `reselect_required=1`。
2. **局域网 `53` 透明劫持、白名单豁免 `853 (DoT)` 拦截与 `UDP 443 (QUIC)` 回落（`P2-1`、`P2-2`、`A4`）**：`mr_config.sh` 在 `dnsmasq` 监听 `lan_ipaddr` 时自动挂载 `MR_LAN_DNS` 与 `MERLINRAY` 将 `br0` `UDP/TCP 53` 重定向至本机前端端口，并在 `MERLINRAY_FWD` 对非 `mr_whitelist` 目的的 `TCP/UDP 853`（可通过 `mr_custom_whitelist` 放行自有 DoT 服务器）与代理目标的 `UDP 443` 返回拒绝，迫使客户端平滑回落至受代理接管的 IPv4 `TCP 443`。
3. **OpenSSL `RSA-2048` 签名防降级更新、14 版历史清单固定摘要与仅 CA `curl` 传输（`P2-6`、`A1` 至 `A3`）**：`mr_update.sh` 与 `sh/install.sh` 内置官方 `RSA-2048` 公钥核验 `version.json.sig` 与 `sha256sum.txt.sig`，`upgrade` 与已装机单行安装通过 POSIX `awk` 点分数字比较强制要求 `online_ver > cur_ver` 防重放降级；回滚 `v1.0.0` 至 `v1.0.13` 强制比对内置 14 条官方 `sha256sum.txt` 固定 SHA-256 常量；四类清单与签名文件仅走带 CA 校验的 `curl`，失败即中止且不回退 `wget`。
4. **看门狗指数退避、`tmpfs` 状态输出与零 Python 路由器对等（`P2-3`、`S6`、`P3-7` 至 `P3-9`）**：持续重载失败按 `4m..30m` 指数退避且仅在首次撤除接管时重启一次 `dnsmasq`；`mr_status.sh` 改写内存盘 `/tmp/merlinray_runtime_status.json` 消除 JFFS 闪存写放大；全仓路由器脚本清零 Python 调用并动态同步 `User-Agent` 版本号。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)（v1.0.14 DOI: [`10.5281/zenodo.25465479`](https://doi.org/10.5281/zenodo.25465479)）
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.15 ~ 7.28 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.28 MiB`, `7,632,896 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.17 MiB`, `7,522,655 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.28 MiB`, `7,632,889 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.28 MiB`, `7,632,891 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.17 MiB`, `7,522,659 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.17 MiB`, `7,522,656 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.15 MiB`, `6,450,513 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
