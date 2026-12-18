## MerlinV2Ray v1.0.9 (Strict IP-Only Rotation Skeleton Disambiguation, Pending-Reselect WebUI Rendering, `ss`-Free IPv6 Wildcard Socket Probing, Zero-Interruption Metadata Sync & Full-Subscription TLS Policy Revocation)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.9** 终审收官版本（经真实 ARM32/ARM64 双栈内核环境 110+ 组全量基线与交叉对抗场景实测通过，历史版本 `v1.0.0` 至 `v1.0.8` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.9 核心修复与加固

1. **同名异参节点严格消歧与纯换 IP 骨架指纹绑定（`P1 · 1`）**：`mr_sub.sh` 新增掩码服务器地址后的连接骨架指纹（`mr_active_rot_fp`）与旧表兄弟节点排他校验。仅当新订阅候选节点原本不存在于旧表其他行，且协议、名称、端口、凭证、加密算法及 TLS/Reality 参数与原选定节点完全一致（唯独服务器 IP 或主机名变更）时才按上游换 IP 自动热切；当原选定节点被删除而旧表中早已存在另一条同名异参节点时，严格拒绝误切并安全停用进入待重选状态。
2. **WebUI 待重选状态显式提示与单节点可选修复（`P1 · 2`）**：`Module_merlinray.asp` 彻底移除 `mr_active_node || "1"` 默认首行高亮，新增待重选状态提示横幅并区分“当前使用”与“已选定（未启用）”。处于 `mr_reselect_required=1` 时不再将任何行标为当前使用，即使列表仅剩 1 条合规节点也完整渲染“选择”按钮，点击后经 `mr_select_target` 后端配置校验通过再原子写入激活节点。
3. **缺失 `ss` 或不支持 `ss -ulne` 时的 IPv6 通配 `[::]:53` 内核探测（`P1 · 3`）**：`mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 严格核验 `ss -ulne` 返回码与 `ino:` 字段；当路由器或精简固件无 `ss` 或不支持扩展套接字信息时，自动采用内核 `AF_INET` UDP 端口占用探针（无 Python 时自动回退 IPv4 DNS 实测）精确识别 `IPV6_V6ONLY=1` 纯 IPv6 监听，消除独立 IPv6 服务对已退出 IPv4 主 `dnsmasq` 的遮蔽，保证诊断告警、Watchdog 自愈与停用直连恢复全部生效且不触碰 IPv6 独立进程。
4. **生效节点未变时的零中断元数据同步（`P2 · 1`）**：订阅轮询或同步仅改变列表顺序、改名或增删非当前节点而当前生效 `xray.json` 摘要与运行健康态未变时，`mr_sub.sh` 仅原子提交节点表元数据，不重启 `xray` 与 `chinadns-ng`，既有活跃 TCP 长连接全程零中断。
5. **全订阅节点触发 TLS 安全拒收时的统一停用撤销（`P2 · 2`）**：当订阅中唯一节点或全部节点均因开启跳过 TLS 证书校验被策略拒收时，与部分节点拒收保持完全一致的安全语义，立即清理旧配置、停用代理恢复直连 DNS 并进入待重选状态（网络拉取失败或非节点格式错误仍保留原配置不断网）。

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

- `merlinray_hnd_v8.tar.gz` (`7.26 MiB`, `7,609,431 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.15 MiB`, `7,499,503 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.26 MiB`, `7,609,422 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.26 MiB`, `7,609,423 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.15 MiB`, `7,499,508 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.15 MiB`, `7,499,504 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.13 MiB`, `6,427,114 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
