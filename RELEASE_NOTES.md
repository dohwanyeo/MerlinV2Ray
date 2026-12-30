## MerlinV2Ray v1.0.15 (Inode-Safe Atomic Self-Upgrade, Xray 26.12+ Flat Outbound Compatibility, Unified Multi-Source Paste Box, Auto-Computed Dist Size Gate & x86_64 Chroot CI Fix)

面向华硕梅林与 KoolCenter 软件中心路由器的 **v1.0.15** 维护增强版本。本版修复 `x86_64` Ubuntu 24.04 GitHub Actions `tmpfs chroot` 缺失 `/usr/lib64` 绑定挂载导致的 Gate 4 报错，将 `install.sh` 安装与回滚全面升级为同文件系统 `dst.new.$$` 摘要核验加 `mv -f` 原子换名并在 `mr_update.sh` 末行采用 `exec` 交棒（彻底消除旧版 `v1.0.13` 在线自升级时的 `inode` 原位覆盖截断），在保持默认打包内核（`v26.11.9` 与 `v25.1.30`）不变的前提下实现 `Xray >= 26.12` 平铺 `settings` 自适应与零 `allowInsecure` 输出，将管理面板双输入框合并为支持多条订阅、节点链接与 Xray 出站 JSON 混贴实时分类及旧键无损迁移的单一 `mr_sources` 输入框，并将双语 README `FAQ4` 体积区间纳入 `dist` 自动生成与门禁断言。全树通过大阪原生 ARM64 **7,776 例**不变量状态矩阵、五道自动化门禁、**33 组** BusyBox `ash` 沙盒故障回归、三命名空间数据面验证与 **21 例**面板异步恢复及混贴单测。历史版本 `v1.0.0` 至 `v1.0.14` 归档原样保留。

### v1.0.15 核心升级

1. **GitHub Actions `tmpfs chroot` `/usr/lib64` 挂载修复（`B1`）**：`tests/sandbox_ash_e2e.sh`、`tests/lan_dataplane_p2.sh` 与 `tests/state_matrix.sh` 补齐 `/usr/lib64`、`/usr/lib32` 与 `/usr/libx32` 绑定挂载，消除 `ubuntu-24.04` `x86_64` 运行器 `chroot: failed to run command '/bin/bash': No such file or directory`（退出码 `127`）故障，确保 `verify-and-build` 与 `deploy-spec-pages` 全链路绿灯跑通。
2. **同文件系统 `inode` 安全原子安装回滚与 `mr_update.sh` 末行 `exec` 交棒（`B2`、`B6`）**：`install.sh` 的 `install_file` 与回滚恢复路径统一改为写入 `dst.new.$$`、设置权限、校验 SHA-256 摘要后再 `mv -f` 原子换名，运行中的旧版 shell 继续持有旧 `inode` 不受新文件字节长度影响；`mr_update.sh` 最后一行改为 `exec /bin/sh /tmp/merlinray/install.sh`；Gate 4 新增第 33 组真实 `v1.0.13` 自升级正向验证与 `e816ee7` 原位覆盖负向对照（重现退出码 `2` 与 `Unterminated`）。
3. **Xray `26.12+` 平铺出站结构前瞻兼容与零 `allowInsecure` 输出（`B3`）**：`mr_sub.sh` 生成 `tlsSettings` 不再写入已移除的 `allowInsecure` 字段，每次同步最多采样一次 `MR_XRAY_BIN version`，当内核版本 `>= 26.12` 时自动输出 `vmess`、`vless` 与 `shadowsocks` 平铺 `settings`，对当前打包的 `v26.11.9` 与 `v25.1.30` 保持 `vnext`/`servers` 输出不变；Gate 3 改为直接调用 `parse_single_uri` 生成配置实测七平台包及官方 `Xray 26.12.22`（`linux-arm64` 与 `linux-amd64`）平铺分支。
4. **面板单一 `mr_sources` 混贴框、实时行级分类与出站 JSON 双重准入（`B4`）**：`Module_merlinray.asp` 将订阅与手动链接合成为单一多行框 `mr_sources`，前端实时明示每行或花括号块归属（`http/https` 订阅、`vless/vmess/ss` 链接、出站 JSON 或无法识别行格式提示，绝不静默丢弃）；后端支持多条订阅顺序拉取、旧键 `mr_sub_url` 与 `mr_manual_uris` 无损自动迁移，以及 `{"outbounds":[...]}` 与单对象 JSON（限 `vmess`/`vless`/`shadowsocks`/`trojan`）经 TLS 安全正则与候选全量配置 `xray run -test` 通过后入表。
5. **双语 README `FAQ4` 体积与预留空间由 `dist` 自动核算并纳入门禁（`B5`）**：`scripts/build_packages.sh` 从 `dist/` 实算七平台包体积区间与建议 `/jffs` 空间并写入 `README.md`、`README.en.md`、`RELEASE_NOTES.md`、`data/release_manifest.json` 与 `data/field_guides.json`，`tests/run_all_gates.py --with-dist` 强制断言两份 README `FAQ4` 数值等于 `dist/` 实算值。

### 系统工程技术报告与软件归档（Zenodo 永久 DOI，CC BY 4.0 / GPL-3.0）

- **软件归档 (`MerlinV2Ray` Zenodo Record)**：Concept DOI [`10.5281/zenodo.25312426`](https://doi.org/10.5281/zenodo.25312426)
- **`TR-2026-01`**：嵌入式 Linux 网关上基于本地 TCP 代理隧道的分域防污染 DNS 架构（DOI: [`10.5281/zenodo.25311961`](https://doi.org/10.5281/zenodo.25311961)）
- **`TR-2026-02`**：面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵（DOI: [`10.5281/zenodo.25311963`](https://doi.org/10.5281/zenodo.25311963)）
- **`TR-2026-03`**：路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制（DOI: [`10.5281/zenodo.25311966`](https://doi.org/10.5281/zenodo.25311966)）
- **`TR-2026-04`**：面向透明网关的 VLESS-XTLS-Reality 客户端指纹伪装与五道自动化门禁验证（DOI: [`10.5281/zenodo.25311968`](https://doi.org/10.5281/zenodo.25311968)）

### 路由器 SSH 单行安装或在线升级

```sh
curl -4fsSL https://merlinv2ray.com/sh | sh
```

### 7 大平台离线安装包（单包 `6.16 ~ 7.29 MiB`，建议可用 JFFS `>= 15 MiB`）

- `merlinray_hnd_v8.tar.gz` (`7.29 MiB`, `7,643,112 B`) : 博通 ARMv8 64位 Linux 4.1/4.19（RT-AX86U、RT-AX86U PRO、RT-AX88U、RT-AX88U PRO、GT-AX6000、GT-AX11000、GT-AX11000 PRO、RT-BE86U、RT-BE88U、RT-BE96U、GT-BE98、GT-BE98 PRO、RT-AC86U、GT-AC2900、RT-AX68U）
- `merlinray_hnd.tar.gz` (`7.18 MiB`, `7,532,968 B`) : 博通 ARMv7 32位 Linux 4.1/4.19（TUF-AX3000、TUF-AX3000 V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-AX56U V2、RT-AX57、ZenWiFi XT8、TUF-BE3600、RT-BE58U）
- `merlinray_mtk.tar.gz` (`7.29 MiB`, `7,643,105 B`) : 联发科 ARMv8 64位 Linux 5.4（TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 (ROG 魔盒)、GS-BE7200X）
- `merlinray_ipq64.tar.gz` (`7.29 MiB`, `7,643,105 B`) : 高通 Wi-Fi 7 64位 Linux 5.4（TUF-BE6500）
- `merlinray_ipq32.tar.gz` (`7.18 MiB`, `7,532,973 B`) : 高通 Wi-Fi 7 32位 Linux 5.4（ZenWiFi BD4）
- `merlinray_qca.tar.gz` (`7.18 MiB`, `7,532,969 B`) : 高通 IPQ8074 32位 ABI Linux 4.4（RT-AX89X）
- `merlinray_arm.tar.gz` (`6.16 MiB`, `6,460,752 B`) : 经典 384/386 Linux 2.6.36 Go 1.23 构建（RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300、R6300V2）

- 官方网站与 67 条机型查包器：<https://merlinv2ray.com/>
- 学术技术报告与 DOI 归档门户：<https://dohwanyeo.github.io/MerlinV2Ray/>
