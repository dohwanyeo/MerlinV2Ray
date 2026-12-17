# TR-2026-02: 面向 67 款华硕梅林与 KoolCenter 固件路由器的跨代内核与 ELF ABI 兼容矩阵

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311963](https://doi.org/10.5281/zenodo.25311963) (Concept DOI: 10.5281/zenodo.25311962)
- **PDF (15542 bytes, MD5 66f973c9518dc11a77149882e252c904)**: https://merlinv2ray.com/research/kernel-abi-hardware-compatibility-matrix/paper.pdf
- **License**: CC BY 4.0

## 摘要

华硕梅林（Asuswrt-Merlin）与 KoolCenter 改版固件横跨近十五年的嵌入式 Linux 内核与处理器用户态 ABI 演进，从停留在 Linux 2.6.36.4（ARMv7）的博通 BCM4708/4709 经典机型，一直延伸至运行 Linux 5.4 的联发科 Filogic 与高通 IPQ5322 Wi-Fi 7 平台（含 64 位 AArch64 与 32 位兼容用户态分化）。若使用单一现代 Go 工具链编译全平台二进制，Go 1.24 及以上运行时在 Linux 2.6.36 内核上会直接触发 FATAL: kernel too old 崩溃，导致 RT-AC68U、RT-AC88U 等存量主力路由无法启动。本报告建立了覆盖 7 大离线包架构、67 条机型目录（63 款华硕原生机型与 4 款网件刷梅林改版固件机型）的精确兼容矩阵：为 Linux 2.6.36 平台锁定 Go 1.23 编译的 Xray-core v25.1.30，为 Linux 4.1 至 5.4 平台采用 Go 1.27 编译的 Xray-core v26.11.9，并将单包体积严格收敛在 6.11 至 7.23 MiB。

**Keywords**: Linux Kernel ABI, ARMv7, AArch64, Go Runtime Compatibility, Asuswrt-Merlin, KoolCenter, ELF Verification, FAIR Hardware Catalog

## 1. 内核世代断层与 Go 1.23 对 Linux 2.6.36 的兼容临界点

初代 ARMv7 架构的华硕梅林路由器（博通 BCM4708 与 BCM4709 平台，涵盖 RT-AC68U、RT-AC66U B1、RT-AC88U、RT-AC3100、RT-AC5300，以及刷入梅林改版固件的网件 R6300V2、R6400、R7000、R8000）受限于博通原厂 SDK6 驱动，内核长期锁定在 Linux 2.6.36.4。自 Go 1.24 起，Go 官方运行时移除了对 Linux 2.6 内核系统调用与线程初始化结构的兼容，直接编译的新版 Xray 在此类设备上尚未进入主函数便会崩溃退出。

为避免抛弃存量老机型或拖累新款 Wi-Fi 6/7 路由器的加密传输性能，MerlinV2Ray 在 CI 构建流水线中实施确定性双工具链分叉：arm 包固定以 Go 1.23 编译 Xray-core v25.1.30（在 Linux 2.6.36 上完整保留 VLESS-XTLS-Reality、VMess 与 Shadowsocks 能力），其余 6 个 Linux 4.1 至 5.4 平台统一以 Go 1.27 编译 Xray-core v26.11.9。

## 2. 同芯异构用户态位宽识别与软件中心准入契约

在嵌入式路由领域，仅凭芯片型号不足以判断用户态 ELF 位宽。例如博通 HND 世代的 RT-AC86U 虽搭载 64 位 ARMv8 处理器，原厂及改版固件却运行 32 位 armv7l 用户态（需装 hnd 包），而同世代 GT-AC5300、RT-AX88U 与 GT-AX6000 则运行纯 64 位 aarch64 用户态（适用 hnd_v8 包）；高通 Wi-Fi 7 世代同样存在 ipq32（如 TUF-BE3600、RT-BE58U）与 ipq64（如 TUF-BE6500）的位宽分化。

为此系统构建了双重防呆屏障：第一，data/models.json 遵循 FAIR 科学数据溯源原则（Wilkinson 等，2016），结构化收录 67 条机型记录的芯片、内核、位宽、固件分支与皮肤标识；第二，SSH 安装器与离线包内 install.sh 在运行期实测 sc-endpoint platform、uname -m 与 uname -r，任何位宽或内核世代不匹配均在写盘前直接拦截退出。

## 3. JFFS 闪存体积预算、UPX 解压核验与边界说明

老款华硕路由器的 /jffs 分区剩余空间通常仅有 16 至 32 MiB。通过编译期符号裁剪（-s -w）与经 CI 第三道门禁双向校验（upx -t 完整性检测加 upx -d 还原后 QEMU 实跑）的二进制压缩，7 大离线包实测体积严格控制在 6.11 至 7.23 MiB 之间。考虑到事务化升级需先建立完整校验快照再替换旧文件，文档统一建议可用 JFFS 空间不少于 15 MiB，且 install.sh 会在装前按 df -k 动态核算可回收私有目录空间。

适用边界说明：华硕官方原厂固件及未预装软件中心的原生版梅林不包含 /koolshare 与 /usr/bin/skipd 运行环境，部署前需处于已启用 KoolCenter/KoolShare 软件中心的改版固件环境。

## 表 1. 七大硬件平台 ELF ABI、最低内核版本、工具链锁定与安装包体积实测表

| 离线包标识 | ELF 指令集 | 内核版本范围 | Xray 与 Go 运行时 | .valid 准入标签 | 单包实测体积 |
| --- | --- | --- | --- | --- | --- |
| arm | ARM (32 位 EABI5) | Linux 2.6.36 | Xray v25.1.30 / Go 1.23 | arm384 arm | 6.11 MiB |
| hnd | ARM (32 位 EABI5) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | hnd hnd_v7 | 7.23 MiB |
| hnd_v8 | AArch64 (64 位) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | hnd hnd_v8 | 6.99 MiB |
| qca | ARM (32 位 EABI5) | Linux 4.4 | Xray v26.11.9 / Go 1.27 | qca | 7.23 MiB |
| mtk | AArch64 (64 位) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | mtk | 6.99 MiB |
| ipq32 | ARM (32 位 EABI5) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | ipq32 | 7.23 MiB |
| ipq64 | AArch64 (64 位) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | ipq64 | 6.99 MiB |

## 术语定义与 Wikidata 锚定

- **MR-TERM-ELF-GATE (按内核世代分叉工具链的 ELF 离线封装)** [Q1343830](https://www.wikidata.org/entity/Q1343830): 针对 Linux 2.6.36 的 arm 架构固定使用 Go 1.23 工具链，针对 Linux 4.1 及以上的 armv7l 与 aarch64 平台采用 Go 1.27 工具链，并经 readelf 头与 QEMU 指令集实跑核验的构建策略。
- **MR-TERM-LINUX-USERSPACE (64 位内核与 32 位用户态固件非对称分化)** [Q388](https://www.wikidata.org/entity/Q388): 在博通 BCM4906/4908 与高通 IPQ5018 等 64 位 ARMv8 芯片上，因固件编译选项不同而分化出 32 位 armv7l 用户态（hnd、ipq32）与纯 64 位 aarch64 用户态（hnd_v8、ipq64）的系统特征。

## 已核验参考文献

1. Wilkinson, Mark D., Dumontier, Michel, Aalbersberg, IJsbrand Jan, Appleton, Gabrielle, Axton, Myles, Baak, Arie (2016). **The FAIR Guiding Principles for scientific data management and stewardship**. *Scientific Data*. https://doi.org/10.1038/sdata.2016.18
2. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
3. Lu, Shuaibing, Pang, Jianmin, Pan, Yaomin, Tan, Jie, Dai, Tao (2015). **A MPI-Friendly Efficient Static Binary Translator Based on QEMU**. *2015 International Conference on Computer Science and Mechanical Automation (CSMA)*. https://doi.org/10.1109/csma.2015.14
4. Eastlake, D., Hansen, T. (2011). **US Secure Hash Algorithms (SHA and SHA-based HMAC and HKDF)**. *RFC Editor*. https://doi.org/10.17487/RFC6234
5. Rescorla, E. (2018). **The Transport Layer Security (TLS) Protocol Version 1.3**. *RFC Editor*. https://doi.org/10.17487/RFC8446
6. Wilson, Greg, Bryan, Jennifer, Cranston, Karen, Kitzes, Justin, Nederbragt, Lex, Teal, Tracy K. (2017). **Good enough practices in scientific computing**. *PLOS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1005510
7. Sandve, Geir Kjetil, Nekrutenko, Anton, Taylor, James, Hovig, Eivind (2013). **Ten Simple Rules for Reproducible Computational Research**. *PLoS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1003285
8. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
