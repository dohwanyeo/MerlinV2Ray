# FG-2026-01: Field Runbook: Diagnosing Split-Horizon 7913/7914 Router DNS & Fail-Open Recovery

- **Target Release**: MerlinV2Ray v1.0.2
- **Underlying Zenodo DOI**: [TR-2026-01 (10.5281/zenodo.25311961)](https://dohwanyeo.github.io/MerlinV2Ray/en/research/split-horizon-dns-tcp-tunnel/)
- **English Original PDF**: https://merlinv2ray.com/en/research/split-horizon-dns-tcp-tunnel/paper.pdf (17044 B, MD5 4ffb0fdc23640fc7214a9daf41ea43df)

When LAN devices experience poisoned overseas DNS answers or timeout after a firmware/plugin update, run the three deterministic SSH checks below to verify the local UDP 7913 to TCP 7914 DNS tunnel and automatic fail-open recovery.

## Router SSH Diagnostic & Action Matrix

| Field Check | Router SSH Command | Healthy Output | Symptom & Immediate Fix |
| --- | --- | --- | --- |
| 1. One-Line Health Gate | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --doctor | LOCAL_HEALTHY=1, DNS_TRUST_OK=1, UPSTREAM_OK=1, HEALTH_STATE=healthy, HEALTHY=1 | If HAS_7914=0, run /bin/sh /koolshare/scripts/mr_sub.sh sync to rebuild config |
| 2. Kernel Socket Table | grep -E ':0D05|:1EEF|:5BA0' /proc/net/tcp | State column 0A (LISTEN) for ports 3333 (0D05), 7914 (1EEF), and 23456 (5BA0) | Missing 1EEF indicates stale config; run mr_config.sh restart |
| 3. Local DNS Query Test | nslookup example.com 127.0.0.1 | Returns valid A/AAAA records without timeout | If upstream node is dead, run mr_config.sh stop to restore ISP DNS immediately |
| 4. Watchdog Cron Check | cru l | grep -E 'mr_watchdog|mr_sub_sync' | Shows */2 * * * * mr_watchdog and scheduled mr_sub_sync | Re-run mr_config.sh start to re-register cron self-healing hooks |

## Step 1: Catching Stale-Daemon Drift Beyond Naive PID Checks

Checking only whether an xray PID exists misses the classic failure where a long-running process still holds an older configuration lacking the local 127.0.0.1:7914 DNS inbound. MerlinV2Ray v1.0.11 records the SHA-256 hash of /koolshare/merlinray/xray.json into skipd key mr_loaded_cfg_hash on every verified launch.

Running the --doctor command cross-checks disk schema completeness, loaded-hash parity, and hexadecimal socket states in /proc/net/tcp and /proc/net/udp before reporting HEALTHY=1.

## Step 2: How the 2-Minute Fail-Open Watchdog Protects Household LAN DNS

A home gateway must never leave family devices offline when an overseas proxy node drops. Whenever mr_watchdog detects a dead owned PID or missing listening socket on its two-minute schedule, it attempts one preflight-validated restart.

If that restart fails, data-plane teardown removes /jffs/configs/dnsmasq.d/merlinray.conf (stripping no-resolv) and restarts dnsmasq to restore normal ISP resolution while keeping mr_sub_sync active for unattended recovery.
