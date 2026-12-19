## MerlinV2Ray v1.0.10 (Atomic Node-Table Version & Identity Selection Guard, Cold-Recovery Sibling Exclusion Proof, Legacy-`ss` Per-Socket IPv6 Dual-Stack Probing, Default 5s Upstream DNS Timeout Restoration & Explicit DNS-Restore Failure Alerting)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.10** 终审收官版本（经大阪原生 ARM32/ARM64 双栈内核环境 135+ 组全量基线与对抗场景实测通过，历史版本 `v1.0.0` 至 `v1.0.9` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.10 核心修复与加固

1. **面板切换节点列表版本与非凭据标识原子校验（`P1 · 1`）**：`Module_merlinray.asp` 渲染节点表时记录列表版本摘要与每行非凭据标识，`use_node` 同时提交行号、列表版本与目标节点非凭据标识；`mr_sub.sh` 与 `mr_config.sh` 的 `sync`/`cron`、`select`、`apply`/`reload` 全程共用 `/tmp/merlinray_tx.lock` 事务互斥锁，后端在锁内原子核验当前列表版本与目标节点唯一性。当后台定时同步已重排或替换节点而旧页面尚未刷新时，无论不同名节点还是同名异端口节点均严格拒绝误切、保持原连接并提示刷新页面。
2. **缺失 `nodes.tsv` 冷恢复时的先验兄弟节点排除证明（`P1 · 2`）**：`mr_sub.sh` 在每次同步与选点落盘时持久化非当前节点的出站摘要集合 `mr_prior_other_fps`（单节点表记为 `NONE`）。当 `nodes.tsv` 被误删或不可读时，仅在具备先验排除记录且候选节点不属于旧表既有其他行的前提下才允许按 `mr_active_rot_fp` 自动换 IP 热切；旧表早已存在的同名同端口同凭据异址备用节点在主节点删除后立即停用并进入待重选状态，单节点正常换 IP 冷恢复继续保持无感更新。
3. **旧版 `ss` 无 `v6only` 字段环境下的 IPv6 通配 `[::]:53` 内核实测判定（`P1 · 3`）**：`mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 不再因 `ss -ulne` 输出含 `ino:` 就将缺失 `v6only:1` 的 `[::]:port` 通配套接字假定为双栈监听。凡目标端口 `[::]:port` 通配行未显式报告 `v6only:1`，一律结合 `bindv6only` 与内核 `AF_INET` UDP 绑定冲突探针（无 Python 环境自动回退 IPv4 DNS 实测）逐端口核验真实双栈覆盖能力，在旧版 `iproute2 4.1.1 / ss150706`、裁剪输出及无 `ss` 环境下均准确检出主 IPv4 `dnsmasq` 故障并完成自愈与停用恢复。
4. **`ChinaDNS-NG` 默认 5 秒上游响应超时恢复（`P1 · 4`）**：`mr_config.sh` 移除 `chn`、`global`、`gfw` 三种模式下硬编码的 `-o 2` 参数，恢复 `ChinaDNS-NG` 默认 5 秒上游响应等待窗口（支持可选 `mr_cdns_timeout` 自定义配置），确保 2.7 秒高延迟跨境有效应答以及上游 4 秒 TCP 空闲断连后的首次客户端 DNS 查询稳定返回。
5. **TLS 全部拒收且本地 DNS 恢复失败时的置顶故障反馈（`P2 · 1`）**：`mr_sub.sh` 在自动停用分支中完整捕获 `mr_config.sh stop` 返回状态并写入显式本地 DNS 故障告警；`mr_status.sh` 导出 `dns_restore_failed` 字段，`Module_merlinray.asp` 在代理已停用但本地主 DNS 端口恢复失败时于状态栏与提示横幅明确显示“本地主 DNS 恢复失败，当前无法解析域名”，不再笼统显示子进程未就绪。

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

### 7 大平台离线安装包（单包 `6.13 ~ 7.26 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.26 MiB`, `7,612,211 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.15 MiB`, `7,502,276 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.26 MiB`, `7,612,204 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.26 MiB`, `7,612,203 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.15 MiB`, `7,502,280 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.15 MiB`, `7,502,277 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.13 MiB`, `6,429,902 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
