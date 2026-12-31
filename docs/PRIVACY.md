# 隐私与可选故障上报说明 / Privacy & Opt-In Failure Reporting

## 1. 默认零遥测原则 / Zero Background Telemetry by Default

MerlinV2Ray 在软件中心网页离线安装、路由器后台透明分流、看门狗巡检、`cron` 同步以及 `curl ... | sh` 非交互管道运行期间**零遥测、零后台上报**。

仅当您在**交互式 SSH 终端**（`stdin` 与 `stdout` 均为 TTY 且 `/dev/tty` 可读写）执行安装或升级遇到中止故障时，脚本才会先完整打印本地脱敏后的 8 字段 JSON 原文，并以**默认关闭（`[y/N]`，回车不发送）**方式询问是否匿名上报错误码。

MerlinV2Ray sends **zero background telemetry** during Software Center Web UI installs, router daemon operation, watchdog checks, `cron` tasks, and `curl ... | sh` piped execution. Only when an interactive SSH TTY session (`/dev/tty` openable) aborts with an error does the installer print the full sanitized 8-field JSON payload and prompt `[y/N]` (default **`N`**; pressing Enter sends nothing).

## 2. 固定八字段清单（上限 4 KB）/ Exact 8-Field Payload Schema (4 KB Max)

| 字段名 / Field | 说明 / Description | 示例 / Example |
| :--- | :--- | :--- |
| `schema_version` | 固定协议版本 / Fixed schema version | `"1.0"` |
| `project` | 固定项目标识 / Project identifier | `"merlinv2ray"` |
| `version` | 插件版本号 / Plugin version | `"1.0.15"` |
| `platform_or_distro` | 路由器平台标识 / Router platform tag | `"hnd_v8"` |
| `arch` | CPU 架构 / CPU architecture | `"aarch64"` |
| `step_code` | 故障步骤枚举码 / Deterministic step code | `"JFFS_SPACE_LOW"` |
| `error_class` | 错误类别枚举 / Error category code | `"PREFLIGHT_ABORT"` |
| `error_line_normalized` | 本地纯 POSIX 正则剥离全部 IP、域名、URL、UUID、分享串与凭据后的摘要 / Locally sanitized error token | `"ERR_JFFS_BELOW_15MIB"` |

客户端与服务端均执行二次正则拦截；任何含有 IPv4、IPv6、域名、URL、UUID、`vmess://` / `vless://` / `ss://` / `trojan://` 链接或 `Bearer` 令牌的载荷均会被整包拒收。排障建议完全由本地脚本内置静态表按 `step_code` 查询，设备绝不打印或执行服务端返回的任何文本。

## 3. 网段去重哈希与 90 天留存期 / No Raw IP Storage & 90-Day Retention

服务端**不存储客户端 IP 地址**，仅使用每日轮换的随机盐对 IPv4 `/24` 或 IPv6 `/48` 网段计算单向 HMAC-SHA256 截断哈希前缀用于 7 天去重计数；聚合指纹计数在 **90 天**后自动过期清理。

Raw client IP addresses are **never stored**. Only a daily-salted HMAC-SHA256 prefix of the IPv4 `/24` or IPv6 `/48` subnet is used for 7-day deduplication, and aggregated fingerprint records expire automatically after **90 days**.

## 4. 永久关闭方法 / Permanent Opt-Out

- 单次参数关闭 / CLI flag: `--no-report`
- 环境变量永久关闭 / Environment variable: `export MV2R_NO_REPORT=1`
