Diagnostics indicate an issue on the local `127.0.0.1:7914` DNS split-tunnel path (mode: `{{routing_mode}}`, symptom: `{{symptom}}`).

Checklist:
1. Confirm the active outbound TLS node is reachable from the router WAN interface and its UTC clock skew is under 60 seconds.
2. Run `/koolshare/scripts/mr_status.sh probe` over SSH to inspect upstream DNS latency and watchdog status.

Architecture details: https://merlinv2ray.com/en/

***
*Automated reply, reviewed by maintainers*
