## MerlinV2Ray v1.0.1 (Private Binary Isolation, Dual-Daemon DNS Gate & Linux 2.6 Compatibility)

针对独立交付审计反馈完成的 **v1.0.1** 安全与可靠性正式版更新（原 `v1.0.0` 保持不可变归档，已安装用户可直接在线升级至 `v1.0.1`）：

### v1.0.1 核心修复与加固

1. **修复 ChinaDNS-NG TCP 上游链路并增加双进程验活门禁**：Xray 新增本机 `127.0.0.1:7914` 加密 DNS 转发入站，`chinadns-ng` 改用标准 `-t tcp://127.0.0.1#7914`（按 `gfw` / `chn` / `global` 模式分别配 `-d chn` / `-4 mr_chnroute` / `-d gfw`）；必须同时验活自有 `xray` 与 `chinadns-ng` 进程后才切 `dnsmasq`，任一异常自动回退原厂直连 DNS 并拒绝假绿。
2. **私有目录 `/koolshare/merlinray/bin/` 与 PID 归属隔离**：核心二进制不再写入共享 `/koolshare/bin/`，启停改走私有 PID 文件加 `/proc/<pid>/cmdline` 路径校验，彻底移除通用 `killall`，与其他共存插件互不覆盖、互不误杀。
3. **事务级安装升级自动回滚与原子订阅预检**：拷贝失败或升级后重启失败均自动回滚上一版并以非零码退出；`mr_sub.sh` 在 `/tmp` 完成 `xray run -test` 后才更新节点表，热重载失败不刷掉重试摘要。
4. **Linux 2.6.36 老内核 Go 1.23 专版兼容编译**：`merlinray_arm.tar.gz` 采用 Go 1.23 编译 `Xray v25.1.30`（符合官方 Linux 2.6.32+ 内核要求，包体积约 5.6 MiB），其余 6 个现代 4.x/5.4 内核平台采用 `Xray v26.11.9`（约 7.2 MiB）。

### 一句话脱敏 AI 部署 / 路由器 SSH 单行安装或升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（与 `data/models.json` 严格一致）

- `merlinray_hnd_v8.tar.gz` : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

官网 67 条机型目录检索与校验清单：<https://merlinv2ray.com/>
