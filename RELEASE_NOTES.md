## MerlinV2Ray v1.0.8 (Subscription Node Identity Fingerprint Binding, Dual-Stack IPv6-Only DNS Coexistence Isolation, Self-Seeding Watchdog Cooldown & Strict Legacy Verification)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.8** 终审收官版本（经真实 ARM32/ARM64 双栈内核环境 86 组全量基线与交叉对抗场景实测通过，历史版本 `v1.0.0` 至 `v1.0.7` 归档原样保留，发布工作流强制校验 7 大离线包跨主机 SHA-256 逐字节一致）：

### v1.0.8 核心修复与加固

1. **订阅更新节点身份指纹绑定与五种不安全 TLS 别名统一硬拒（`P1 · 1`）**：`mr_sub.sh` 将当前启用节点从行号索引升级为规范化出站配置 SHA-256 指纹（`mr_active_fp`）绑定（配置参数完全相同时以节点显示名消歧）。当前置节点因开启跳过证书校验被剔除、上游增删节点或列表重排时，无论离线同步还是后台 `cron` 自动更新均自动重映射至原节点新行号，保持运行中 `xray.json` 逐字节不变；若原选定节点已被上游删除、转为不安全 TLS 参数或出现完全重复歧义，立即报错并拒绝静默切往首行节点。同时在 `VLESS` 与 `VMess` 双协议入口统一拦截 `allowInsecure`、`insecure`、`skip-cert-verify`、`skipCertVerify`、`tlsAllowInsecure` 全部五种参数名。
2. **双栈 IPv4/IPv6 地址族隔离与纯 IPv6 独立 DNS 共存（`P1 · 2`）**：重构 `mr_base.sh`、`plugin/merlinray/install.sh` 与 `sh/install.sh` 的套接字归属与监听核验逻辑，显式区分 `inet4`、`inet6_mapped`、`inet6_dual` 与 `inet6_only`（识别 `[::1]` 回环及 `ss -ulne` 下 `v6only:1` 的 `[::]` 纯 IPv6 套接字）。同机运行 `[::1]:53` 或 `[::]:53`（`IPV6_V6ONLY=1`）独立 IPv6 解析器时，停用、升级回滚与卸载均准确识别并重载主 IPv4 `dnsmasq` 恢复普通及原分流域名直连解析，同时确保纯 IPv6 解析器 PID 全程不受干扰。
3. **Watchdog 缺失时间戳自动补种自愈与无工具重启稳定窗口（`P2 · 3`）**：`mr_config.sh` 采用临时文件原子替换写入重试计数与冷却时间戳；当升级遗留或异常导致仅存 `3` 次计数而缺失时间戳时，自动补种当前时间开启有界冷却窗口并在期满后执行受控试探自愈，消除永久停摆隐患；无查询工具环境下重启 `dnsmasq` 后增加就绪稳定核验窗口。
4. **旧版回滚无探测工具口径收敛与原生 ARM64 门禁直跑（`P2 · 4`）**：`sh/install.sh --doctor` 仅在 `LEGACY_LAYOUT=1` 且实测 `DNS_FRONT_OK=1` 时返回 `HEALTH_STATE=legacy_disabled_dns_ok`，缺少探测工具（`DNS_FRONT_OK=unverified`）时严格输出 `HEALTH_STATE=unverified_probe`；`tests/qemu_elf_gate.sh` 在原生 `aarch64` 主机缺少 `qemu-aarch64-static` 时自动启用原生二进制直跑校验。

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

### 7 大平台离线安装包（单包 `6.13 ~ 7.25 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.25 MiB`, `7,606,085 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.15 MiB`, `7,495,767 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.25 MiB`, `7,606,080 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.25 MiB`, `7,606,079 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.15 MiB`, `7,495,771 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.15 MiB`, `7,495,768 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.13 MiB`, `6,423,473 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
