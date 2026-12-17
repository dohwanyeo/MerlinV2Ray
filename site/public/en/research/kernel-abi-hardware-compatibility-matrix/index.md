# TR-2026-02: Multi-Architecture ELF ABI and Kernel Boundary Matrix for 67 Asuswrt-Merlin and KoolCenter Router Models

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311963](https://doi.org/10.5281/zenodo.25311963) (Concept DOI: 10.5281/zenodo.25311962)
- **PDF (15542 bytes, MD5 66f973c9518dc11a77149882e252c904)**: https://merlinv2ray.com/en/research/kernel-abi-hardware-compatibility-matrix/paper.pdf
- **License**: CC BY 4.0

## Abstract

Router firmware distributions derived from Asuswrt-Merlin and KoolCenter span nearly fifteen years of Linux kernel and CPU userspace ABI evolution, ranging from Broadcom BCM4708/4709 boards stuck on Linux 2.6.36.4 (ARMv7) to MediaTek Filogic and Qualcomm IPQ5322 Wi-Fi 7 routers running Linux 5.4 (AArch64 and 32-bit ARMv7). Shipping a single Go runtime binary across these generations fails because Go 1.24+ removed compatibility with Linux 2.6.36 syscalls and VDSO structures, triggering immediate kernel-too-old aborts on RT-AC68U and RT-AC88U class devices. This report documents MerlinV2Ray's seven-package hardware matrix covering 67 cataloged entries (63 native ASUS models and 4 Netgear KoolCenter firmware ports), pairing Go 1.23 Xray-core v25.1.30 for arm with Go 1.27 Xray-core v26.11.9 for Linux 4.1 through 5.4 targets while maintaining 6.11 to 7.23 MiB offline tarball budgets.

**Keywords**: Linux Kernel ABI, ARMv7, AArch64, Go Runtime Compatibility, Asuswrt-Merlin, KoolCenter, ELF Verification, FAIR Hardware Catalog

## 1. Kernel Generation Boundaries and the Go 1.23 / Linux 2.6.36 Cliff

First-generation ARMv7 Asuswrt-Merlin routers (BCM4708 and BCM4709, including RT-AC68U, RT-AC66U B1, RT-AC88U, RT-AC3100, RT-AC5300, and documented KoolCenter Netgear ports R6300V2, R6400, R7000, and R8000) remain anchored on Broadcom SDK6 with Linux kernel 2.6.36.4. Starting with Go 1.24, the standard Go runtime requires Linux kernel >= 3.2 (and >= 3.17 for unfallback getrandom assumptions), causing modern Xray builds to abort during runtime initialization before main() executes.

Rather than abandoning legacy hardware or downgrading modern Wi-Fi 6/7 routers, MerlinV2Ray splits compilation deterministically in CI: arm packages compile Xray-core v25.1.30 under Go 1.23 (retaining full VLESS-XTLS-Reality, VMess, and Shadowsocks support on Linux 2.6.36), while hnd, hnd_v8, qca, mtk, ipq32, and ipq64 compile Xray-core v26.11.9 under Go 1.27.

## 2. Userspace Bit-Width Disambiguation and SoftCenter Gate Contract

Model names alone are insufficient when firmware variants run 32-bit userspace atop a 64-bit SoC. On Broadcom HND (RT-AC86U uses 32-bit armv7l userspace despite an ARMv8 CPU, whereas GT-AC5300, RT-AX88U, and GT-AX6000 run full 64-bit aarch64) and Qualcomm Wi-Fi 7 (TUF-BE3600 and RT-BE58U use 32-bit ipq32soft userspace on IPQ5018/5322, whereas RT-BE88U and GT-BE98 use 64-bit HND/IPQ64), installing a 64-bit ELF binary on 32-bit userspace fails with Exec format error.

MerlinV2Ray combines two independent safeguards: (1) data/models.json catalogs all 67 entries following FAIR provenance principles (Wilkinson et al., 2016) with explicit firmwareVendor, soc, kernel, arch, and UI skin fields; and (2) both sh/install.sh and plugin/merlinray/install.sh query /koolshare/bin/sc-endpoint platform alongside uname -m and uname -r at runtime, rejecting mismatched tarballs prior to modifying /koolshare.

## 3. JFFS Storage Budget, UPX Integrity, and Scope Limitations

Legacy routers frequently expose only 16 to 32 MiB of free /jffs flash. Through dead-symbol stripping (-s -w) and verified UPX compression (tested via upx -t and full upx -d decompression followed by QEMU execution in CI Gate 3), all seven offline packages remain between 6.11 and 7.23 MiB. Because transactional upgrades temporarily stage a verified backup snapshot before replacing binaries, we recommend at least 15 MiB of free /jffs space (and install.sh dynamically computes effective reclaimable space from /koolshare/merlinray/bin before proceeding).

Scope note: Official upstream Asuswrt-Merlin and stock ASUS firmware do not bundle KoolCenter skipd/softcenter; users on stock Merlin must either have the KoolCenter software center environment present (/koolshare and /usr/bin/skipd) or flash the corresponding KoolCenter Merlin-based build.

## Table 1. Seven-Platform ELF ABI, Kernel Floor, Toolchain Pinning, and Archive Size Matrix

| Package | ELF Machine | Kernel Floor | Xray / Go Runtime | .valid Tags | Archive Size |
| --- | --- | --- | --- | --- | --- |
| arm | ARM (32-bit EABI5) | Linux 2.6.36 | Xray v25.1.30 / Go 1.23 | arm384 arm | 6.11 MiB |
| hnd | ARM (32-bit EABI5) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | hnd hnd_v7 | 7.23 MiB |
| hnd_v8 | AArch64 (64-bit) | Linux 4.1 / 4.19 | Xray v26.11.9 / Go 1.27 | hnd hnd_v8 | 6.99 MiB |
| qca | ARM (32-bit EABI5) | Linux 4.4 | Xray v26.11.9 / Go 1.27 | qca | 7.23 MiB |
| mtk | AArch64 (64-bit) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | mtk | 6.99 MiB |
| ipq32 | ARM (32-bit EABI5) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | ipq32 | 7.23 MiB |
| ipq64 | AArch64 (64-bit) | Linux 5.4 | Xray v26.11.9 / Go 1.27 | ipq64 | 6.99 MiB |

## Defined Terms & Wikidata Grounding

- **MR-TERM-ELF-GATE (Split-Toolchain Kernel-Bounded ELF Packaging)** [Q1343830](https://www.wikidata.org/entity/Q1343830): Compiling arm (Linux 2.6.36) executables with Go 1.23 while compiling Linux >= 4.1 armv7l and aarch64 targets with Go 1.27, validated via readelf headers and QEMU syscall execution.
- **MR-TERM-LINUX-USERSPACE (Asymmetric 64-Bit Kernel / 32-Bit Userspace Firmware Split)** [Q388](https://www.wikidata.org/entity/Q388): Hardware platforms such as Broadcom BCM4906/4908 and Qualcomm IPQ5018 where 64-bit ARMv8 Cortex-A53 cores execute either 32-bit armv7l userspace (hnd, ipq32) or 64-bit aarch64 userspace (hnd_v8, ipq64).

## Verified References

1. Wilkinson, Mark D., Dumontier, Michel, Aalbersberg, IJsbrand Jan, Appleton, Gabrielle, Axton, Myles, Baak, Arie (2016). **The FAIR Guiding Principles for scientific data management and stewardship**. *Scientific Data*. https://doi.org/10.1038/sdata.2016.18
2. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
3. Lu, Shuaibing, Pang, Jianmin, Pan, Yaomin, Tan, Jie, Dai, Tao (2015). **A MPI-Friendly Efficient Static Binary Translator Based on QEMU**. *2015 International Conference on Computer Science and Mechanical Automation (CSMA)*. https://doi.org/10.1109/csma.2015.14
4. Eastlake, D., Hansen, T. (2011). **US Secure Hash Algorithms (SHA and SHA-based HMAC and HKDF)**. *RFC Editor*. https://doi.org/10.17487/RFC6234
5. Rescorla, E. (2018). **The Transport Layer Security (TLS) Protocol Version 1.3**. *RFC Editor*. https://doi.org/10.17487/RFC8446
6. Wilson, Greg, Bryan, Jennifer, Cranston, Karen, Kitzes, Justin, Nederbragt, Lex, Teal, Tracy K. (2017). **Good enough practices in scientific computing**. *PLOS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1005510
7. Sandve, Geir Kjetil, Nekrutenko, Anton, Taylor, James, Hovig, Eivind (2013). **Ten Simple Rules for Reproducible Computational Research**. *PLoS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1003285
8. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
