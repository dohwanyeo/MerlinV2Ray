# FG-2026-03: 路由器 JFFS 闪存空间核算、多插件安全共存与一键无损回退指南

- **适用版本**: MerlinV2Ray v1.0.2
- **底层学术档案**: [TR-2026-03 (10.5281/zenodo.25311966)](https://dohwanyeo.github.io/MerlinV2Ray/research/transactional-jffs-upgrade-isolation/)
- **下载英文原文 PDF**: https://merlinv2ray.com/research/transactional-jffs-upgrade-isolation/paper.pdf (14478 B, MD5 7ae5b3454b0e074adaf8abdf934e132b)

老款华硕路由器的 /jffs 分区往往只有 32 至 64 MiB。因为 MerlinV2Ray v1.0.12 在覆盖升级前会先建立带 SHA-256 清单的完整快照备份，装前确认 15 MiB 可用空间即可确保断电或拷盘异常时 100% 自动回滚到升级前状态。

## 现场 SSH 终端核验与处置速查表

| 运维场景 | 路由器 SSH 执行命令 | 安全判定标准 | 备注说明 |
| --- | --- | --- | --- |
| 查 JFFS 剩余空间 | df -Pk /jffs && du -sk /koolshare/merlinray/bin 2>/dev/null | 可用空间 + 旧版可回收私有目录 >= 15360 KB (15 MiB) | 空间不足时先在软件中心卸载长期不用的废弃大插件 |
| 验同机插件零污染 | ls -la /koolshare/merlinray/bin /koolshare/bin/xray 2>/dev/null | 自有核心仅在 /koolshare/merlinray/bin，不改动 /koolshare/bin | 进程启停只读自有 PID 并核对 /proc/<pid>/cmdline |
| 保留节点回退旧版 | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --rollback 1.0.1 | 输出 HEALTHY=1，原订阅与节点表 nodes.tsv 完整保留 | 回退包直接拉取 GitHub/边缘不可变版本归档并验 SHA-256 |
| 干净卸载还原网络 | curl -4fsSL https://merlinv2ray.com/sh | sh -s -- --uninstall | MERLINRAY 规则链清空、原厂 DNS 恢复、其他插件照常运行 | 零 killall 调用，绝不误杀同机其他工具进程 |

## 第一步：升级前如何清理 JFFS 分区积压垃圾

如果路由器提示 JFFS 可用空间不足 15 MiB，先执行 du -sh /jffs/* /koolshare/* | sort -h 查看大文件分布。常见占满空间的原因是系统历史 syslog.log-1 日志未轮转，或早期卸载不干净遗留的孤儿压缩包（如 /tmp 或 /jffs 下的残余 .tar.gz）。

清理无关大日志或在软件中心卸载闲置插件后，无需手动删除旧版 MerlinV2Ray：安装脚本会自动核算 /koolshare/merlinray/bin 可回收体积，并在写盘前生成 manifest.tsv 校验清单。

## 第二步：多插件共存核验（零共享目录覆盖、零 killall）

如果你路由器上同时装有其他网络诊断工具，可以在升级或重启 MerlinV2Ray 前后对比其他工具的进程 PID（ps w | grep xray）。MerlinV2Ray 全仓脚本只操作命令行以 /koolshare/merlinray/bin/ 开头的自有进程，同机其他插件的运行态与二进制文件不会受到任何触碰。
