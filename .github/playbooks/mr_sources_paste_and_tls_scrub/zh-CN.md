面板来源框校验提示（输入类型：`{{input_kind}}`）：

1. 来源框支持混贴 `https://` 订阅地址、`vless://` / `vmess://` / `ss://` 节点链接、以及标准 `{"outbounds":[...]}` 或单条出站 JSON 对象。
2. 出于传输安全底线，任何包含跳过 TLS 证书校验（如 `allowInsecure=1` 或 `true`）的节点均会被 `scrub` 安全门禁自动拒收，请为节点配置有效证书后再导入。

节点导入规范：https://merlinv2ray.com/

***
*自动回复，由维护者复核*
