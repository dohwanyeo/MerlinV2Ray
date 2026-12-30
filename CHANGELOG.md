# Changelog

## [1.0.15] - 2026-12-30

- GitHub Actions `tmpfs chroot` 多架构动态库挂载修复（`tests/sandbox_ash_e2e.sh`、`tests/lan_dataplane_p2.sh`、`tests/state_matrix.sh`）：补齐 `/usr/lib64`、`/usr/lib32` 与 `/usr/libx32` 绑定挂载，解决 `x86_64` Ubuntu 24.04 运行器执行 Gate 4 `chroot /bin/bash` 时缺少动态链接器 `/lib64/ld-linux-x86-64.so.2` 报退出码 `127` 导致 `deploy-spec-pages` 被跳过的问题。
- 同文件系统原子换名覆盖与 `exec` 交棒防自升截断（`plugin/merlinray/install.sh`、`plugin/merlinray/scripts/mr_update.sh`）：`install_file` 与回滚恢复路径统一改为先写 `dst.new.$$`、设权并核验 SHA-256 摘要后再 `mv -f` 原子替换目标路径以保持旧进程原有 `inode`，同时将 `mr_update.sh` 末行改为 `exec /bin/sh /tmp/merlinray/install.sh` 彻底不再续读旧脚本文件。
- Xray `26.12+` 平铺出站结构按版本自适应与零 `allowInsecure` 输出（`plugin/merlinray/scripts/mr_sub.sh`、`tests/qemu_elf_gate.sh`）：移除生成 `tlsSettings` 中的 `allowInsecure` 字段（完整保留不安全节点拒收与清洗逻辑），每次同步仅采样一次 `MR_XRAY_BIN version` 并在内核 `>= 26.12` 时切换 `vmess`、`vless` 与 `shadowsocks` 平铺 `settings` 结构（对现有 `v26.11.9` 与 `v25.1.30` 七平台包保持原有 `vnext`/`servers` 结构不变），Gate 3 实跑七包与官方 `Xray 26.12.22` 双架构 `run -test` 校验。
- 面板单一多行 `mr_sources` 混贴框与出站 JSON 校验入表（`plugin/merlinray/webs/Module_merlinray.asp`、`plugin/merlinray/scripts/mr_sub.sh`、`plugin/merlinray/scripts/mr_config.sh`）：合并双输入框为单一 `mr_sources` 多行框，前端实时按行与花括号块明示识别多条 `http/https` 订阅、`vless/vmess/ss` 链接、出站 JSON（`{"outbounds":[...]}` 或单个出站对象，限 `vmess`/`vless`/`shadowsocks`/`trojan`）及无法识别行提示，后端支持旧键 `mr_sub_url` 与 `mr_manual_uris` 无损回退迁移并对出站 JSON 执行 TLS 安全正则加候选配置 `run -test` 双重准入校验。
- 双语 README `FAQ4` 离线包体积与建议预留空间由 `dist/` 自动核算断言（`scripts/build_packages.sh`、`tests/run_all_gates.py`、`README.md`、`README.en.md`）：打包脚本直接从 `dist/` 实算七平台最小与最大 `MiB` 及建议 `/jffs` 预留值写入中英文 README `FAQ4` 标记区间，并由 `run_all_gates.py --with-dist` 强制断言一致，彻底杜绝手工填写体积数字。
- 真实 `v1.0.13` 自升级回归与原位覆盖负向对照入列第 33 组沙盒门禁（`tests/sandbox_ash_e2e.sh`）：沙盒内安装官方已发布 `v1.0.13` 离线包并调用其自有 `/koolshare/scripts/mr_update.sh upgrade` 升级至候选包断言退出码 `0`、`stderr` 为空、版本号与完成标记一致，同时以 `e816ee7` 原位 `cp -f` 作为负向对照稳定重现退出码 `2` 与 `Unterminated` 报错。

## [1.0.14] - 2026-12-21

- 单一 7 字段进程绑定 `.live` 运行记录与纯两态对账（`mr_base.sh`、`mr_sub.sh`、`mr_config.sh`、`mr_status.sh`、`sh/install.sh`）：`/var/run/merlinray_xray.live`（`0600` 权限）绑定 `pid`、`start_ticks`、`cfg_sha256`、`node_fp`、`name_sha256`、`mode` 与 `generation` 作为唯一运行时真相；`mr_live_reconcile` 退化为纯两态（记录存在则单向修复磁盘与 DBus 派生缓存且不重启存活 Xray，记录缺失则进入进程身份未知安全态），移除跨函数全局变量 `lr_allow_choices`；订阅更新删改原活动节点时保持现有 Xray 连接不断流并置 `reselect_required=1`（`S8a`）。
- 原子 `mr_active_state` 单键提交与 `node_fp` 主键化（`mr_base.sh`、`mr_sub.sh`、`Module_merlinray.asp`）：合并活动节点六键为单键 JSON `mr_active_state` 加单调代际号 `gen`（综合 DBus、`/tmp/merlinray_active_gen.hw` 高水位与 `.live`），单次 `mr_set_checked` 原子提交；新增纯 POSIX `awk` 递归多行 JSON 键序规范化器 `mr_json_canon_awk` 生成 `node_fp` 主键，面板选点 RPC 同时核验 `ver`、`uid` 与 `fp`，同配置双别名切换免重启刷新标签，未变节点表零写入快速返回。
- OpenSSL `RSA-2048` 签名验签、点分数字防降级、14 版历史清单固定摘要与仅 CA `curl` 清单传输（`mr_update.sh`、`sh/install.sh`、`mr_base.sh`、`scripts/build_packages.sh`）：内置 `RSA-2048` 公钥在解压前核验 `version.json.sig` 与 `sha256sum.txt.sig`；`upgrade` 与已装机安装通过 POSIX `awk` 点分数字比较强制要求 `online_ver > cur_ver`（相等报已最新返回 `0`，更小拒绝降级并提示改用 `rollback`，`A1`）；回滚至 `v1.0.0` 至 `v1.0.13` 强制核对内置 14 条官方 GitHub Release `sha256sum.txt` 固定 SHA-256 常量（`A2`）；`version.json`、`sha256sum.txt`、`version.json.sig`、`sha256sum.txt.sig` 四类清单文件仅走带 CA 校验的 `curl`，失败即中止且不回退无证书校验的 `wget`（`A3`）。
- 局域网 `br0` `53` 劫持、白名单豁免 `853 (DoT)` 拦截与 `udp 443 (QUIC)` 回落防护（`mr_config.sh`、`mr_sub.sh`、`README.md`、`README.en.md`、`books/BOOK.md`）：`dnsmasq` 监听 `lan_ipaddr` 时由 `MR_LAN_DNS` 与 `MERLINRAY` 将局域网 `UDP/TCP 53` 透明重定向至本机前端端口；`MERLINRAY_FWD` 在两条 `TCP/UDP 853` `REJECT` 规则前各置一条 `mr_whitelist` 目的 `RETURN`（支持 `mr_custom_whitelist` 放行自有 DoT 服务器，文档 FAQ 明示安卓私人 DNS 严格模式与 iOS 加密 DNS 描述文件断网影响及配置方法，`A4`），并按 `gfw`/`chn`/`global` 模式拒绝代理目标的 `udp 443` 流量迫使平滑回落 `TCP 443`，移除入站无效 `quic` 嗅探；文档明示 IPv4 数据面边界与 `ChinaDNS-NG -N` 过滤 `AAAA` 行为。
- 看门狗重载指数退避、运行状态改写 `tmpfs` 与移除 Python 回退（`mr_config.sh`、`mr_status.sh`、`mr_base.sh`、`sh/install.sh`）：看门狗对连续失败的 `do_reload` 按 `4m..30m` 指数退避，`teardown_dataplane if_taken_over` 仅在首次撤除接管配置时重启一次 `dnsmasq`；`mr_status.sh` 改写 `tmpfs` `/tmp/merlinray_runtime_status.json` 停止轮询写 `skipd`；彻底移除路由器脚本全部 Python 回退，`mr_fetch_url` 动态读取插件版本输出 `User-Agent`；`scripts/build_packages.sh` 自动从 `dist` 生成 `RELEASE_NOTES.md` 七包字节数与 MiB 区间（`A5`）。
- 自动化验证与全量状态矩阵收口（`tests/state_matrix.sh`、`tests/sandbox_ash_e2e.sh`、`tests/lan_dataplane_p2.sh`、`tests/control_state.sh`、`tests/panel_recovery.cjs`）：新增 `7,776` 例笛卡尔积不变量与冷态活性恢复矩阵（`I1..I4` 及 `i2_liveness_checked` 冷启动恢复活性断言，`A7`）、三命名空间真包数据面套件（含白名单 `853` 放行与非白名单 `853` 拒绝断言）、`tmpfs chroot` 隔离沙盒 `32` 组故障回归与 `15` 例面板异步时序恢复单测。

## [1.0.13] - 2026-12-20

- 停用与巡检串行化（`mr_config.sh`）：定时巡检 `watchdog` 与网络钩子 `nat` 改在共享事务锁内执行并在锁内重读启用开关，`stop` 首先写入 `mr_enable=0`，消除停用返回成功后巡检又拉起代理、DNS 与转发规则的竞态。
- 后台路径以运行中连接为准修复记录（`mr_sub.sh`、`mr_config.sh`、`mr_base.sh`）：新增 `mr_live_reconcile`，定时同步与巡检先以存活 Xray 与 `mr_loaded_cfg_hash` 唯一匹配节点行，修复落后的磁盘 `xray.json` 与 DBus 活动记录且不重启 Xray；巡检仅在守护进程真实退出或端口失效时才热重载。
- 节点表版本提交失败即关闭（`mr_sub.sh`、`mr_status.sh`）：旧版本标识无法清除时停止发布新列表与计数并保留完整快照，错误提示如实区分；状态端输出按 `nodes.tsv` 计算的权威版本 `table_ver`。
- 面板刷新序号与开关同步（`Module_merlinray.asp`）：状态与节点表请求绑定序号丢弃迟到回调，读取失败撤除高亮，状态端与缓存的版本、行数、活动节点任一不一致即禁用选择，未改动的启用开关跟随路由器状态。
- 事务锁统一截止时间（`mr_base.sh`）：残留锁目录清理失败也计入 30 秒单调时钟上限，超时报错并回收临时资源。
- 回归用例补强：独立终审 29 组故障场景全部转为断言用例，磁盘与活动记录回退类场景新增同一 TCP 连接持续回显与 Xray PID 不变两项独立断言，停用与巡检重叠三种时序各重复 10 次。

## [1.0.12] - 2026-12-19

- 梅林固件 BusyBox `flock` 参数全兼容非阻塞有界等待锁（`mr_base.sh`）：废除华硕梅林 BusyBox `1.25.1` 与 `1.36.1` `flock` 小程序（`getopt32(argv, "sxnu")`）不支持的 `-w` 选项，改为在独立进程探测文件上校验 `-n` 能力后，在统一互斥锁 `/tmp/merlinray_tx.flock` 与原子 `pid` 锁目录上基于 `/proc/uptime` 单调时钟实现 30 秒有界非阻塞轮询等待，同时在 `mr_rpc_run` 补齐无 `flock` 环境守卫，确保 BusyBox `1.25.1`、BusyBox `1.36.1`、`util-linux` 与无 `flock` 四类环境的全新安装、订阅同步、启动、运行中停用及并发竞争全部一致通过。
- 运行中进程与 `mr_loaded_cfg_hash` 联合定权防回跳（`mr_sub.sh`）：`refresh_nodes_from_sources`、`ensure_node_identity_metadata` 与 `migrate_xray_schema` 在磁盘 `xray.json` 与 DBus 活动节点身份不一致时，联合核对存活 `xray` 守护进程 PID 与已加载配置摘要 `mr_loaded_cfg_hash`；当运行进程与已加载摘要证明当前真实连接为节点 B 而磁盘被恢复为旧节点 A 配置时，保持节点 B 进程 PID 与真实流量不中断并自动修复磁盘 `xray.json`，无法由运行态唯一确认冲突时拒绝自动改选或盲目启动。
- 待重选意图跨重启双持久化与历史节点表禁首行默认回退（`mr_base.sh`、`mr_sub.sh`、`mr_status.sh`、`sh/install.sh`）：在清空失效活动节点前先落盘并读回校验 `/koolshare/merlinray/reselect_required` 与 DBus `mr_reselect_required=1`，即使单次 DBus 写失败仍可靠停用失效连接、恢复直连 DNS 并保留跨重启可识别的待重选状态；既有 `nodes.tsv` 历史节点表缺少活动身份时严禁默认选定首行节点，仅在校验通过用户显式提交的节点选择后才清除待重选标记。
- 面板状态刷新与只读节点表联动同步及节点列表元数据整体提交（`Module_merlinray.asp`、`mr_status.sh`、`mr_sub.sh`）：`mr_status.sh` 输出当前列表版本、节点计数与活动标识；面板点击“检测连通性”或刷新状态检出版本、活动节点、运行态或待重选变化时，异步重读最新节点表前立即撤除旧行“当前使用”高亮并禁用过期操作按钮，重读完成后仅更新只读节点区而完整保留用户未保存的表单输入；`mr_commit_node_table_dbus` 对 `(mr_node_list, mr_node_count, mr_node_list_ver)` 执行先置空版本再逐项校验的原子提交，任一项写入失败即保持版本失效并禁用旧行切换。
- `ChinaDNS-NG` 本地 `7914` TCP 隧道会话复用生命周期收紧（`mr_config.sh`、`tests/qemu_elf_gate.sh`）：将可信上游参数更新为 `-t tcp://127.0.0.1#7914?life=3`（支持可选 `mr_cdns_tcp_life` 覆写），在保留 3 秒内并发突发查询复用热连接的同时，于远端 TCP DNS 空闲 4 秒断连前主动退役空闲会话，消除 4.06 秒窗口内写入半关闭代理流引发的 3 秒等待延迟，确保快上游单次 UDP 查询在 2.5 秒截止内稳定返回且不影响在途慢应答。

## [1.0.11] - 2026-12-19

- 升级路径完整节点表摘要补齐与严格 `v1:`/`u1:` 选点门禁（`plugin/merlinray/install.sh`、`mr_sub.sh`、`Module_merlinray.asp`）：升级安装与 `migrate_xray_schema`（含既有 `xray.json` 已符合 `7914` 结构及未启用状态）均从真实 `nodes.tsv` 立即生成完整连接参数列表版本 `mr_node_list_ver`（`v1:`）与行级标识 `uid`（`u1:`），并回填活动节点指纹；彻底移除面板 `s1:`/`m1:` 纯显示字段降级分支，缺少可靠版本标识时面板禁用行切换并提示先同步订阅，后端严格拒绝仅含显示字段的切换请求，防止同名同端口节点更换地址或密钥后被旧页面误选。
- 关键 DBus 状态写入读回校验、事务回滚与运行配置一致性守护（`mr_base.sh`、`mr_sub.sh`、`sh/install.sh`）：新增 `mr_set_checked`、`mr_del_checked` 与 `mr_restore_kv`，对节点切换及订阅同步涉及的关键 DBus 键执行退出码与读回双重核验，任一键持久化失败立即回滚 `xray.json`/`nodes.tsv` 与全部已写键并返回非零错误；同步前交叉核对 `mr_active_node`、`mr_active_fp` 与当前通过校验的 `xray.json` 出站定义，拒绝仅凭陈旧行号把正在运行的节点切回原行，并在 `sh/install.sh --doctor` 中新增 `ACTIVE_NODE_MATCH` 失步检出。
- 内核 `flock` 事务锁与残留空锁目录即时回收（`mr_base.sh`、`mr_config.sh`、`uninstall.sh`）：`mr_with_tx_lock` 接入内核文件锁 `/tmp/merlinray_tx.flock` 并在启动 `xray`、`chinadns-ng` 后台守护进程前显式关闭锁文件描述符，避免进程异常退出或外部残留无属主空目录 `/tmp/merlinray_tx.lock` 阻塞 `mr_config.sh stop`；无 `flock` 环境同步采用原子 `pid` 落盘与短窗口无属主空目录回收。
- 外部修复本地主 DNS 后的面板横幅实时消警（`Module_merlinray.asp`）：`refresh_status` 在每次加载及手动点击“检测连通性”收到 `mr_status.sh` 最新探测结果后同步刷新 `db_mr` 与 `#mr_reselect_notice` 横幅，当外部已恢复 `dnsmasq` 解析且仍处于待重选节点状态时，首次打开面板即撤除“本地主 DNS 恢复失败”告警并准确保留待重选提示。

## [1.0.10] - 2026-12-19

- 面板节点切换列表版本与非凭据标识原子校验（`Module_merlinray.asp`、`mr_sub.sh`、`mr_base.sh`、`mr_config.sh`）：面板渲染节点表时同步绑定列表版本摘要 `mr_node_list_ver` 与行级非凭据标识 `uid`（离线无摘要回退结构签名），点击“选择”或“切换”时一并提交 `mr_select_target`、`mr_select_ver` 与 `mr_select_uid`；`sync`/`cron`、`select` 与 `apply`/`reload` 共用事务互斥锁 `/tmp/merlinray_tx.lock`，后端在锁内实时复算当前节点表版本与目标唯一性，旧页面未刷新或目标存在重复歧义时立即拒绝切换并保持既有连接。
- 缺失 `nodes.tsv` 冷恢复路径的先验兄弟节点排除校验（`mr_sub.sh`）：每次成功同步或切换节点时在 DBus 持久化非当前行的归一化出站摘要集合 `mr_prior_other_fps`（单节点表记为 `NONE`）；当 `nodes.tsv` 丢失或不可读时，仅在具备独立先验排除记录且候选节点未曾作为旧表其他行存在的前提下才允许按 `mr_active_rot_fp` 执行纯换地址热切，彻底消除旧表既有备用兄弟节点在主节点删除后误接管的风险。
- 旧版 `ss`（输出 `ino:` 但无 `v6only:` 字段）下的 IPv6 通配 `[::]:53` 双栈归属逐套接字核验（`mr_base.sh`、`plugin/merlinray/install.sh`、`sh/install.sh`）：废除按全局 `ss -ulne` 成功与否将未标 `v6only:1` 通配套接字一律归为双栈的假设；凡目标端口 `[::]:port` 通配行未在 `ss` 输出中显式带 `v6only:1`，统一执行 `bindv6only` 与内核 `AF_INET` UDP 端口绑定冲突探针（无 Python 回退 IPv4 DNS 实测），确保 `iproute2 4.1.1 / ss150706` 等旧工具环境中主 IPv4 `dnsmasq` 失效仍被准确检出并由 Watchdog 及停用流程自愈恢复。
- `ChinaDNS-NG` 上游响应超时默认值恢复（`mr_config.sh`）：移除 `chn`、`global`、`gfw` 三种分流模式下硬编码的 `-o 2`（2 秒超时）参数，恢复 `ChinaDNS-NG` 默认 5 秒上游超时窗口（同时保留可选 `mr_cdns_timeout` 自定义覆写），解决跨境高延迟节点 2.7 秒慢响应及上游 4 秒空闲断连重连期间首包查询被提前丢弃的问题。
- 全订阅 TLS 策略拒收与本地 DNS 恢复失败并发时的显式故障提示（`mr_sub.sh`、`mr_status.sh`、`Module_merlinray.asp`）：订阅自动停用路径完整保留 `mr_config.sh stop` 退出码与日志并追加本地主 DNS 恢复失败告警；`mr_status.sh` 输出 `dns_restore_failed` 状态位，面板运行状态栏与待重选横幅在 `!running` 且本地主 DNS 端口无响应时优先置顶提示“本地主 DNS 恢复失败，当前无法解析域名”。

## [1.0.9] - 2026-12-18

- 订阅同步同名节点消歧与严格换 IP 骨架指纹核验（`mr_sub.sh`）：第二级“上游自动换 IP”匹配仅在候选节点未作为其他行存在于旧节点表，且除服务器 `address` 外的协议、显示名、端口、密钥或 UUID、加密套件、传输层与 TLS/Reality 参数逐项完全一致（`mr_active_rot_fp`）时生效；旧表原有同名异参兄弟节点在主用节点被移除后绝不误触发静默切换，自动停用代理并进入 `mr_reselect_required=1` 待重选状态。
- 路由器 WebUI 待重选与未启用状态精确渲染（`Module_merlinray.asp`、`merlinray.css`、`mr_status.sh`）：移除 `mr_active_node || "1"` 首行默认高亮回退；`mr_reselect_required=1` 时显示显式停用待重选提示条，单节点与多节点列表全部渲染可点击“选择”按钮，点击时通过 `mr_select_target` 经后端预检通过后原子落盘生效。
- 无 `ss` 或不支持 `ss -ulne` 环境下的 IPv6 通配 `[::]:53` 双栈归属实测判定（`mr_base.sh`、`plugin/merlinray/install.sh`、`sh/install.sh`）：显式校验 `ss -ulne` 退出码与 `ino:` 扩展套接字元数据输出；当精简系统缺失 `ss` 或不支持 `-e` 参数时，通过内核 `AF_INET` UDP 绑定冲突探针与 IPv4 DNS 实测回退区分 `IPV6_V6ONLY=1` 纯 IPv6 监听与真实双栈监听，确保主 IPv4 `dnsmasq` 异常退出后诊断、Watchdog 自愈与停用恢复均可靠执行且不干扰独立 IPv6 解析器。
- 活跃节点配置未变更时的零中断订阅同步（`mr_sub.sh`）：当当前生效节点的 `xray.json` 摘要、服务器地址及双子进程与前端 DNS 健康度均未变化（仅其他节点增删改名或列表顺序重排）时，仅原子更新节点表元数据而不重启 `xray` 与 `chinadns-ng`，保持既有 TCP 长连接不断流。
- 订阅内唯一或全部节点因不安全 TLS 参数被拒收时的安全撤销（`mr_sub.sh`）：当新订阅全部节点均因跳过证书校验被安全策略拒收时，立即清空失效节点表与 `xray.json`、置位 `mr_reselect_required=1` 并停用透明代理恢复直连 DNS，杜绝继续运行已被上游废弃的不安全旧配置。

## [1.0.8] - 2026-12-18

- 订阅同步与定时更新（`mr_sub.sh sync`、`cron`、`migrate_schema`）将当前选定节点从位置行号改为规范化出站配置指纹（`mr_active_fp`）与显示名联合绑定：前方或中间节点因不安全 TLS 参数过滤、上游增删或顺序重排导致行号变化时，原选定合规节点自动映射到新表对应行且落盘配置逐字节不变；若原选定节点被上游删除、违规开启跳过证书校验或出现不可区分重复项，立即拒绝静默切换至首行节点并提示手动重选。
- 统一补齐 `VLESS` 与 `VMess` 五种跳过证书校验参数别名（`allowInsecure`、`insecure`、`skip-cert-verify`、`skipCertVerify`、`tlsAllowInsecure`，大小写无关）的入口拒收与落盘校验规则。
- 双栈地址族套接字归属识别（`mr_base.sh`、`plugin/merlinray/install.sh`、`sh/install.sh`）：按 `inet4`、`inet6_mapped`、`inet4 0.0.0.0`、`inet6_dual ::` 四级优先级判定 IPv4 前端入口持有进程，彻底排除 `[::1]:53` 与 `IPV6_V6ONLY=1` 的 `[::]:53` 纯 IPv6 独立解析服务干扰，确保双栈同机共存下停用、回滚与卸载均可靠重载主 `dnsmasq` 恢复全量域名解析且不触碰 IPv6 独立进程。
- `mr_config.sh watchdog` 在仅存重试计数而缺失冷却起始时间戳时自动原子补齐当前时间戳并进入有界冷却保护窗口，期满自动恢复单次试探自愈；无探测工具环境下重启 `dnsmasq` 后增加端口稳定窗口以消除首个查询竞态。
- `sh/install.sh --doctor` 在 `LEGACY_LAYOUT=1` 且缺少 DNS 查询工具（`DNS_FRONT_OK=unverified`）时严格返回 `HEALTH_STATE=unverified_probe`，仅在实测 `DNS_FRONT_OK=1` 时输出 `legacy_disabled_dns_ok`；`tests/qemu_elf_gate.sh` 原生兼容 `aarch64` 主机直跑测试。

## [1.0.7] - 2026-12-17

- 按目标前端地址、端口与通配监听覆盖关系逐端点判定 UDP 套接字归属，拆分受管 `dnsmasq` 入口与第三方自定义解析器入口：同机其他内网地址运行独立 DNS 服务时，停用、升级回滚与卸载三条路径均精确重载主 `dnsmasq` 并校验受管进程代次替换及双类域名探针，同时严保同机独立 DNS 进程 PID 不变。
- 在订阅解析层（`parse_single_uri`）与最终配置落盘/迁移层（`build_xray_config_from_tsv`、`mr_verify_xray_schema`、`migrate_xray_schema`、`sh/install.sh`）双处统一拒绝 `allowInsecure`、`insecure`、`skip-cert-verify` 等降低 TLS 证书校验的节点设置，指定切换被拒或不存在节点 ID 时直接拒绝并保留原可用配置，保障 `arm`（`Xray v25.1.30`）与其余 6 平台（`Xray v26.11.9`）行为完全一致。
- `mr_config.sh watchdog` 在连续 3 次重启达上限后进入受控冷却保护窗口（默认 `1800s`），冷却期内零重复调用，冷却期满仅放行单次恢复试探；`sh/install.sh --doctor` 与 `mr_status.sh` 实测 `DNS_FRONT_OK=1` 时同步清零重试计数以恢复完整 3 次自愈预算。
- `sh/install.sh --doctor` 新增 `LEGACY_LAYOUT` 输出字段，回滚至 `1.0.0/1.0.1` 且直连 DNS 已恢复（`DNS_FRONT_OK=1`）时输出独立状态 `HEALTH_STATE=legacy_disabled_dns_ok`，与当前版本文件缺失的 `local_fault` 明确区分。

## [1.0.6] - 2026-12-17

- 停用与回滚阶段新增目标端口 `dnsmasq` 进程代数（`pid:starttime`）替换校验与“普通直连域名 + 随机防缓存原 `gfwlist` 分流域名对照宽带直连上游”双类探测：当固件服务重启命令返回 `0` 但旧 `dnsmasq` 未重载、原分流域名仍发往已停 `7913` 超时时，停用与回滚立即判恢复失败（返回非零、不误报恢复成功，仍安装态下保留 `mr_dns_restore_failed=1`，卸载时告警退出非零并清空全部 `mr_*` 键值零残留）。
- 前端监听地址识别扩展至四层渐进提取（`service` 参数、`/etc/dnsmasq.conf`、`/tmp/etc/dnsmasq.conf`、`/jffs/configs/dnsmasq.conf.add` 及 `--conf-file` 的 `listen-address=`、`/proc/net/udp` 中 `dnsmasq` 实际绑定的本地 IP 与 RFC1918 局域网归属），完整兼容仅 LAN 监听、仅回环、通配、多地址与第三方自定义解析器五种形态。
- `mr_config.sh watchdog` 将单轮重启预算设为 `1` 并在实际调用前递增计数，使同一连续故障周期实际调用 `service restart_dnsmasq` 严格封顶 `3` 次；启用态与停用态前端恢复正常时统一清理重试计数与过期 `mr_dns_restore_failed`。
- 内嵌 Python DNS 校验器逐条解包应答区 `A` / `AAAA` RDATA 排除 `0.0.0.0` 与 `::`，与 BusyBox / `dig` 判据对齐；无查询工具时若前端 UDP 监听已消失则直判 `DNS_FRONT_OK=0` 并允许 `watchdog` 自愈；`mr_status.sh` 新增 `DNS_FRONT_OK` 字段同步面板降级态；`mr_sub.sh` 支持 `useSystemCA=1/true`（及 `mr_tls_system_ca=1`）原生启用系统/私有 CA 严格校验。

## [1.0.5] - 2026-12-17

- 新增路由器客户端 DNS 入口（`dnsmasq`）在线探测与归属识别（`DNS_FRONT_PORT`、`DNS_FRONT_OWNER`、`DNS_FRONT_OK`）：当内部 `7913` 正常但前端 `dnsmasq` 停摆时，`--doctor` 立即返回 `HEALTH_STATE=degraded_dns_frontend` 与非零退出码；`mr_config.sh watchdog` 仅在确认 `DNS_FRONT_OWNER=plugin` 时触发受限自愈重启，绝不抢占第三方自定义解析服务。
- 废除停用、数据面撤除与安装回滚退让阶段对 `service restart_dnsmasq` 的静默忽略写法，增加返回码、端口监听与真实 DNS 查询核验。
- 加固无 Python 环境下 `nslookup` 输出解析器，拦截 `NOERROR` 空答案（`ANCOUNT=0`）误判正常。
- 双站可索引页面页脚显式提供可直读的 `index.md` 入口，主站 Worker 同时支持 `/sh` 与 `/sh/install.sh` 获取安装脚本。

## [1.0.4] - 2026-12-17

- 损包回滚至历史 `1.0.0` 时跳过旧版含全局按名杀进程命令的 `mr_config.sh start`，改由新安装器按 `/proc` 路径归属撤除接管并保护同机其他插件独立运行的 `xray` 进程。
- `--doctor` 新增 `ROUTING_MODE` 输出字段，在 `gfw` 与 `chn` 分流模式下将宽带直连 DNS 单独失效判定为 `HEALTH_STATE=degraded_direct_dns`（非零退出码）。
- 无 `python3` 环境废除默认 `53` 端口顶替探测，直接对 `127.0.0.1:7913` 发起端口级查询并校验返回头端口标识。
- 锁定 `3,847` 条 `chnroute.txt` 与 `4,489` 条 `gfwlist.txt` 快照，开启无时间戳确定性构建并在发布工作流强制校验 7 平台包 SHA-256 与仓库清单逐字节一致。

## [1.0.0] - 2026-12-16

- 发布 7 大华硕改版固件平台（`arm`、`hnd`、`hnd_v8`、`qca`、`mtk`、`ipq32`、`ipq64`）纯净版离线安装包（`merlinray_<platform>.tar.gz`，单包约 6 至 7 MiB，适配 15 MiB 小 JFFS 分区机型）。
- 内置裁剪版静态 `Xray v26.11.9` 单核心与 `chinadns-ng 2025.08.09`，纯 POSIX `awk` + `sh` 原生解析 `VLESS Reality`、`VMess` 与 `Shadowsocks` Base64 订阅及单节点链接，支持每 6 小时自动静默同步热重载。
- 彻底清零路由器管理面板外部网络请求与滚动广告，原生适配 `ASUSWRT`、`ROG`、`TUF`、`TS` 四套路由器皮肤，支持软件中心免改脚本直接上传离线包。
- 提供 `https://merlinv2ray.com/sh` 单行 SSH 自动识机型安装、订阅导入、健康体检（`--doctor`）与保配置历史版本回退（`--rollback`），附正规 `::ILANG::v5.0::ENGINEERING_BOOK`（`books/BOOK.md`）与 Agent Skill。
- 上线五道无真机自动化校验门禁（软件中心免拦契约门、网络规则对称门、`qemu-user-static` 三架构实跑门、真 BusyBox `ash` 全流程沙盒门与零私货扫描门）。
