While active, the plugin blocks non-whitelisted outbound `TCP/UDP 853` (DoT) so LAN clients do not bypass split-DNS ipset population. Strict DoT settings (`{{device_os}}`) will report no internet if port 853 is rejected.

Resolution (choose one):
1. Set Private DNS on the device to **Automatic** or **Off** while connected to the router Wi-Fi.
2. Or add your dedicated DoT resolver IP to the plugin whitelist (`mr_whitelist` returns before the 853 reject rule).

Reference: https://merlinv2ray.com/en/

***
*Automated reply, reviewed by maintainers*
