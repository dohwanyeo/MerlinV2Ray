# Router Field Engineering Runbooks & Live SSH Troubleshooting Guides (v1.0.10)

Designed for router administrators running Asuswrt-Merlin and KoolCenter firmware, these four field guides translate core gateway invariants into copy-pasteable LAN SSH diagnostic commands, expected kernel socket outputs, and recovery steps. Full formal proofs and 20-DOI bibliographies remain archived in the Zenodo academic portal.

## Operational Router SSH Runbooks
- **FG-2026-01**: [Field Runbook: Diagnosing Split-Horizon 7913/7914 Router DNS & Fail-Open Recovery](https://merlinv2ray.com/en/research/split-horizon-dns-tcp-tunnel/) · Academic Paper: https://dohwanyeo.github.io/MerlinV2Ray/en/research/split-horizon-dns-tcp-tunnel/ (DOI 10.5281/zenodo.25311961) · [English PDF](https://merlinv2ray.com/en/research/split-horizon-dns-tcp-tunnel/paper.pdf)
- **FG-2026-02**: [Field Runbook: Matching the Exact Offline Tarball Across 67 Router Models](https://merlinv2ray.com/en/research/kernel-abi-hardware-compatibility-matrix/) · Academic Paper: https://dohwanyeo.github.io/MerlinV2Ray/en/research/kernel-abi-hardware-compatibility-matrix/ (DOI 10.5281/zenodo.25311963) · [English PDF](https://merlinv2ray.com/en/research/kernel-abi-hardware-compatibility-matrix/paper.pdf)
- **FG-2026-03**: [Field Runbook: JFFS Flash Budgeting, Plugin Coexistence & Config-Safe Rollback](https://merlinv2ray.com/en/research/transactional-jffs-upgrade-isolation/) · Academic Paper: https://dohwanyeo.github.io/MerlinV2Ray/en/research/transactional-jffs-upgrade-isolation/ (DOI 10.5281/zenodo.25311966) · [English PDF](https://merlinv2ray.com/en/research/transactional-jffs-upgrade-isolation/paper.pdf)
- **FG-2026-04**: [Field Runbook: VLESS Reality Subscription Preflight & Transparent Routing Modes](https://merlinv2ray.com/en/research/reality-tls-transparent-gateway-verification/) · Academic Paper: https://dohwanyeo.github.io/MerlinV2Ray/en/research/reality-tls-transparent-gateway-verification/ (DOI 10.5281/zenodo.25311968) · [English PDF](https://merlinv2ray.com/en/research/reality-tls-transparent-gateway-verification/paper.pdf)

## Router LAN SSH Quick-Recovery Commands
- Auto-detect SoC/kernel & install: `curl -4fsSL https://merlinv2ray.com/sh | sh`
- 7914 DNS tunnel & loaded-hash health gate: `curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor`
- Emergency ISP DNS restore: `/bin/sh /koolshare/scripts/mr_config.sh stop`
- Config-preserving rollback: `curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1`
