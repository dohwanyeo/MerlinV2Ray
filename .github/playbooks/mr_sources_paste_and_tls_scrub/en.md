Source input validation note (type: `{{input_kind}}`):

1. The unified sources box accepts `https://` subscription URLs, `vless://` / `vmess://` / `ss://` URIs, and `{"outbounds":[...]}` or single outbound JSON objects.
2. Nodes requesting disabled TLS certificate verification (`allowInsecure=1` or `true`) are rejected by design. Please use valid TLS certificates on your upstream endpoint.

Configuration guide: https://merlinv2ray.com/en/

***
*Automated reply, reviewed by maintainers*
