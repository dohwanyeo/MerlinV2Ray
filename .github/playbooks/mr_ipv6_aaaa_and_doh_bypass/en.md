Data-plane behavior note for `{{mode}}` mode (topic: `{{topic}}`):

1. Filtering `AAAA` records via `ChinaDNS-NG -N` and rejecting `UDP 443` (forcing clean browser fallback from QUIC to TCP 443) are intentional safeguards against IPv6/QUIC leaks.
2. If a desktop browser enables built-in DoH, DNS queries bypass router `dnsmasq` ipset population; disable standalone browser DoH on LAN clients.

Details: https://merlinv2ray.com/en/

***
*Automated reply, reviewed by maintainers*
