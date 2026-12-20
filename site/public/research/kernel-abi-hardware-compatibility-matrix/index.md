# FG-2026-02: 67 款华硕与网件改版固件路由器选包核对与内核 ABI 现场自检指南

- **适用版本**: MerlinV2Ray v1.0.2
- **底层学术档案**: [TR-2026-02 (10.5281/zenodo.25311963)](https://dohwanyeo.github.io/MerlinV2Ray/research/kernel-abi-hardware-compatibility-matrix/)
- **下载英文原文 PDF**: https://merlinv2ray.com/research/kernel-abi-hardware-compatibility-matrix/paper.pdf (15542 B, MD5 66f973c9518dc11a77149882e252c904)

不同世代的博通或高通路由器存在 32 位与 64 位用户态分化（如 TUF-AX3000 / RT-AX58U 需装 32 位 hnd 包、ZenWiFi BD4 需装 32 位 ipq32 包、RT-AX86U / RT-AC86U 适用 64 位 hnd_v8 包），而 RT-AC68U 等 Linux 2.6.36 老机型必须使用 Go 1.23 专版 arm 包。不确定机型时，用下方命令一秒确认。

## 现场 SSH 终端核验与处置速查表

| 离线包文件 | 适用架构与内核 | v1.0.13 精确体积 (字节) | 典型代表路由器 |
| --- | --- | --- | --- |
| merlinray_hnd_v8.tar.gz | aarch64 (64 位) · Linux 4.1 / 4.19 | 7.27 MiB (7,620,414 B) | RT-AX86U / PRO、RT-AX88U / PRO、GT-AX6000、RT-AC86U、RT-BE88U、GT-BE98 |
| merlinray_hnd.tar.gz | armv7l (32 位) · Linux 4.1 / 4.19 | 7.16 MiB (7,510,499 B) | TUF-AX3000 / V2、TUF-AX5400、RT-AX58U、RT-AX82U、RT-AX56U、RT-BE58U |
| merlinray_mtk.tar.gz | aarch64 (64 位) · Linux 5.4 | 7.27 MiB (7,620,404 B) | TX-AX6000、TUF-AX4200Q、RT-AX57 Go、ZenWiFi BT8P、GS7 |
| merlinray_ipq64.tar.gz | aarch64 (64 位) · Linux 5.4 Wi-Fi 7 | 7.27 MiB (7,620,404 B) | TUF-BE6500 |
| merlinray_ipq32.tar.gz | armv7l (32 位) · Linux 5.4 Wi-Fi 7 | 7.16 MiB (7,510,503 B) | ZenWiFi BD4 |
| merlinray_qca.tar.gz | armv7l (32 位) · Linux 4.4 | 7.16 MiB (7,510,500 B) | RT-AX89X |
| merlinray_arm.tar.gz | armv7l (32 位) · Linux 2.6.36 (Go 1.23) | 6.14 MiB (6,438,140 B) | RT-AC68U、RT-AC88U、RT-AC5300、R6300V2、R7000 |

## 第一步：在路由器 SSH 用一条命令看清真实用户态位宽

登录路由器 SSH 后执行 uname -m && uname -r && nvram get productid。若输出 aarch64 则对应 64 位包（hnd_v8、mtk、ipq64）；若输出 armv7l 且内核为 2.6.36.4 则必须选 merlinray_arm.tar.gz；若输出 armv7l 且内核为 4.1 或 4.19（如 TUF-AX3000、RT-AX58U、RT-BE58U），则选择 merlinray_hnd.tar.gz。

如果不想手工核对，直接运行 curl -4fsSL https://merlinv2ray.com/sh | sh，安装器会自动结合 /koolshare/bin/sc-endpoint 与内核版本拉取唯一匹配的离线包并核对 SHA-256。

## 第二步：最易踩坑的三大机型速记（TUF-AX3000 / AC68U / 双平台 Wi-Fi 7）

1) TUF-AX3000 / RT-AX58U / RT-BE58U 采用博通 32 位 armv7l 用户态固件，网页离线上传必须传 merlinray_hnd.tar.gz（7.16 MiB）；而 RT-AX86U 与 RT-AC86U 运行 64 位 aarch64 用户态，适用 merlinray_hnd_v8.tar.gz（7.27 MiB）。

2) RT-AC68U / RT-AC88U / 网件 R7000 改版固件停留在 Linux 2.6.36 内核，切勿混装其他社区用 Go 1.24+ 编译的二进制；本项目的 merlinray_arm.tar.gz（6.14 MiB）固定由 Go 1.23 编译并在 QEMU 下实跑通过。
