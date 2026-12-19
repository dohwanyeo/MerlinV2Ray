# FG-2026-03: Field Runbook: JFFS Flash Budgeting, Plugin Coexistence & Config-Safe Rollback

- **Target Release**: MerlinV2Ray v1.0.2
- **Underlying Zenodo DOI**: [TR-2026-03 (10.5281/zenodo.25311966)](https://dohwanyeo.github.io/MerlinV2Ray/en/research/transactional-jffs-upgrade-isolation/)
- **English Original PDF**: https://merlinv2ray.com/en/research/transactional-jffs-upgrade-isolation/paper.pdf (14478 B, MD5 7ae5b3454b0e074adaf8abdf934e132b)

Older routers often expose only 32 to 64 MiB of /jffs flash. Because MerlinV2Ray v1.0.10 creates a SHA-256 verified backup snapshot prior to mutating files, confirming 15 MiB of effective headroom guarantees clean rollback even on interrupted writes.

## Router SSH Diagnostic & Action Matrix

| Operation | Router SSH Command | Pass Criterion | Operational Note |
| --- | --- | --- | --- |
| Check JFFS Headroom | df -Pk /jffs && du -sk /koolshare/merlinray/bin 2>/dev/null | Free KB + reclaimable merlinray/bin >= 15360 KB (15 MiB) | Remove unused bulky SoftCenter plugins first if /jffs is full |
| Verify Binary Isolation | ls -la /koolshare/merlinray/bin /koolshare/bin/xray 2>/dev/null | MerlinV2Ray binaries stay inside /koolshare/merlinray/bin only | Lifecycle checks /proc/<pid>/cmdline; zero killall usage |
| Config-Safe Rollback | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1 | Prints HEALTHY=1 while preserving nodes.tsv and settings | Fetches version-pinned tagged release archive with SHA-256 check |
| Clean Uninstall | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --uninstall | Flushes MERLINRAY chains, restores ISP DNS, leaves peers intact | Symmetric teardown verified by CI Gate 2 & Gate 4 |

## Step 1: Reclaiming JFFS Space Safely Before Installation

If /jffs shows less than 15 MiB free, run du -sh /jffs/* /koolshare/* | sort -h over SSH. Stale rotated syslog files or leftover .tar.gz archives from older manual uploads are the most common culprits.

You do not need to uninstall an existing MerlinV2Ray release before upgrading: install.sh automatically accounts for reclaimable /koolshare/merlinray/bin blocks and stages a SHA-256 manifest.tsv backup before mutating any file.

## Step 2: Auditing Zero-Interference Coexistence on Multi-Plugin Routers

On routers running other utilities that place binaries in /koolshare/bin, inspect ps w | grep xray before and after restarting MerlinV2Ray. Because process control matches /proc/<pid>/cmdline strictly against /koolshare/merlinray/bin/, foreign PIDs and shared binaries remain completely untouched.
