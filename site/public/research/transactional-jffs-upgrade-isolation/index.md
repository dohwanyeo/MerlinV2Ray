# TR-2026-03: 路由器 JFFS2 闪存上的事务化升级、私有命名空间隔离与故障安全回滚机制

- **Author**: Yeo, Dohwan (MerlinV2Ray Project)
- **Published**: 2026-12-16 (Version 1.0.2)
- **Zenodo DOI**: [10.5281/zenodo.25311966](https://doi.org/10.5281/zenodo.25311966) (Concept DOI: 10.5281/zenodo.25311965)
- **PDF (14478 bytes, MD5 7ae5b3454b0e074adaf8abdf934e132b)**: https://merlinv2ray.com/research/transactional-jffs-upgrade-isolation/paper.pdf
- **License**: CC BY 4.0

## 摘要

基于 POSIX Shell 编写的传统路由器插件普遍存在两项系统级缺陷：一是直接覆盖 /koolshare/bin 共享二进制并使用全局 killall 杀进程，破坏同机共存插件；二是在内存盘（/tmp）与闪存盘（/jffs）之间跨文件系统执行未检查返回码的 mv/cp 覆盖，一旦闪存满载或写错即留下半损坏状态。在对 v1.0.1 的独立故障注入复审中还发现，当装前备份失败叠加文件复制失败时，回滚分支会误入全新安装清理路径而删空用户原有的 /koolshare/merlinray 配置。本报告形式化阐述了 MerlinV2Ray v1.0.2 的闪存事务升级与私有隔离架构：通过变更前 SHA-256 清单锁死验证（BACKUP_VERIFIED=1）、同分区原子暂存改名、基于 /proc/<pid>/cmdline 的私有进程归属核验及非破坏性端口冲突检测，实现零误伤、零丢数回滚。

**Keywords**: Transactional Recovery, JFFS2 Flash Storage, Atomic Rename, Namespace Isolation, BusyBox Ash, Fault Injection, Rollback Safety

## 1. 预写式快照摘要核验与三分支回滚状态机

经典数据库事务恢复理论（Haerder 与 Reuter，1983）要求在原位修改任何数据页之前，Undo 快照必须先落盘并完成完整性校验。将该准则映射至路由器 BusyBox ash 环境，v1.0.2 的 install.sh 在暂停旧守护进程或触碰 /koolshare 目录前，先遍历现有 /koolshare/merlinray 全部文件与所属脚本，逐一复制并核对源与备份的 SHA-256 摘要写入 manifest.tsv，全部通过后才置位 BACKUP_VERIFIED=1。

若前置备份任一步骤失败，abort_pre_mutation 立即中止退出，旧进程与现有配置零改动。进入写盘阶段后，rollback_and_fail 严格按三分支执行：（A）全新安装失败（HAD_PREV_INSTALL=0）才清理半成品文件；（B）已核验升级失败（HAD_PREV_INSTALL=1 且 BACKUP_VERIFIED=1）先在同分区创建 .merlinray_restore.$$ 暂存目录并逐文件核对 manifest.tsv 摘要，100% 吻合后才以原子 mv 换回原目录；（C）若未持有完整核验标记，严禁执行任何 rm -rf 删除，从根源上杜绝备份失败诱发的二次毁数。

## 2. 同分区原子订阅提交与最小共享机制隔离

遵循 Saltzer 与 Schroeder（1975）提出的“最小共享机制（Least Common Mechanism）”安全设计准则，MerlinV2Ray 将所有可执行文件完全收敛于私有目录 /koolshare/merlinray/bin/ 下，并通过 PID 文件结合 /proc/<pid>/cmdline 命令行路径校验管理生命周期。即便从早期未设 PID 文件的 v1.0.0 在线升级，v1.0.2 的安装器也绝不调用旧版 mr_config.sh（规避旧脚本里的全局杀进程副作用），仅精准匹配命令行含 /koolshare/merlinray/ 的专属进程予以停用，同机其他插件启动的 /koolshare/bin/xray 进程毫发无损。

同理，mr_sub.sh 将候选节点表 .nodes.tsv.new.$$ 与候选配置 .xray.json.new.$$ 直接建立在 /koolshare/merlinray 同分区内而非 /tmp 内存盘，确保 mv 调用底层同文件系统原子 rename(2)，并在双文件落盘摘要核验全部通过后才提交 DBus 状态；任一环节失败立即原样回退双文件与元数据。

## 3. 验证范围与非主张说明

表 1 所列全部 11 项故障注入与历史跨代升级场景，均已在 CI 第四道门禁中实现每次提交全自动回归：测试直接拉取 GitHub Releases 上真实已发布的 v1.0.0 与 v1.0.1 离线包（核对 SHA-256），在 Linux 挂载命名空间与 BusyBox ash 下实跑验证。

非主张声明：同目录 rename(2) 在 Linux VFS 层具备原子切换语义，但极端物理断电恰逢底层裸 NAND/NOR 闪存擦除块垃圾回收时的硬件掉电一致性，仍取决于路由器内核 MTD/JFFS2 驱动自身实现。

## 表 1. MerlinV2Ray v1.0.2 十一项故障注入场景与事务状态机实测结果表

| 注入故障类型 | 触发阶段 | v1.0.2 强制不变量 | 实测故障后系统状态 |
| --- | --- | --- | --- |
| 备份阶段 cp 写失败 | 升级前置快照 | BACKUP_VERIFIED=0 直接无损中止 | 退出码 1，旧版运行进程与节点表分毫未动 |
| 升级后新二进制启动失败 | 装后健康检查 | 同分区暂存区核对 manifest 后原子换回 | 退出码 1，自动恢复旧版文件与双进程在线 |
| 订阅同步中途 mv 失败 | 节点与配置落盘 | 同分区暂存 + 落盘后 SHA-256 双向核验 | 退出码 1，旧 nodes.tsv、xray.json 与 DBus 完整保留 |
| 上游换 IP 时热重载失败 | 运行态热切换 | 数据面卸载与维护 cron 彻底解耦 | 退出码 1，撤除 no-resolv 保直连，定时任务下次自愈 |
| 同机运行第三方共享 xray | v1.0.0 在线升 v1.0.2 | 仅匹配 /koolshare/merlinray/ 专属命令行 | 第三方 PID 持续存活，/koolshare/bin 零修改 |

## 术语定义与 Wikidata 锚定

- **MR-TERM-TX-ROLLBACK (变更前清单核验与同分区暂存原子回滚)** [Q620558](https://www.wikidata.org/entity/Q620558): 在暂停旧进程与写盘前对全部既有文件计算 SHA-256 写入 manifest.tsv，回滚时先在目标同分区暂存区完成全量摘要复核再原子切换目录、且严禁在无核验快照时执行删除的三分支事务模型。
- **MR-TERM-IPTABLES-ISOLATION (非破坏性 Netfilter 链共存与冲突检测)** [Q284612](https://www.wikidata.org/entity/Q284612): 将全部透明转发规则收敛在独立 MERLINRAY NAT 自定义链内，检测到第三方代理链占用 PREROUTING 时安全报错退出、绝不跨插件调用第三方停机脚本的隔离准则。

## 已核验参考文献

1. Haerder, Theo, Reuter, Andreas (1983). **Principles of transaction-oriented database recovery**. *ACM Computing Surveys*. https://doi.org/10.1145/289.291
2. Saltzer, J.H., Schroeder, M.D. (1975). **The protection of information in computer systems**. *Proceedings of the IEEE*. https://doi.org/10.1109/PROC.1975.9939
3. Eastlake, D., Hansen, T. (2011). **US Secure Hash Algorithms (SHA and SHA-based HMAC and HKDF)**. *RFC Editor*. https://doi.org/10.17487/RFC6234
4. Lamb, Chris, Zacchiroli, Stefano (2022). **Reproducible Builds: Increasing the Integrity of Software Supply Chains**. *IEEE Software*. https://doi.org/10.1109/MS.2021.3073045
5. Wilson, Greg, Bryan, Jennifer, Cranston, Karen, Kitzes, Justin, Nederbragt, Lex, Teal, Tracy K. (2017). **Good enough practices in scientific computing**. *PLOS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1005510
6. Sandve, Geir Kjetil, Nekrutenko, Anton, Taylor, James, Hovig, Eivind (2013). **Ten Simple Rules for Reproducible Computational Research**. *PLoS Computational Biology*. https://doi.org/10.1371/journal.pcbi.1003285
7. Boettiger, Carl (2015). **An introduction to Docker for reproducible research**. *ACM SIGOPS Operating Systems Review*. https://doi.org/10.1145/2723872.2723882
8. Sundaresan, Srikanth, de Donato, Walter, Feamster, Nick, Teixeira, Renata, Crawford, Sam, Pescapè, Antonio (2012). **Measuring home broadband performance**. *Communications of the ACM*. https://doi.org/10.1145/2366316.2366337
