# Changelog

## [1.0.0] - 2026-12-16

- 发布 7 大华硕改版固件平台（`arm`、`hnd`、`hnd_v8`、`qca`、`mtk`、`ipq32`、`ipq64`）纯净版离线安装包（`merlinray_<platform>.tar.gz`，单包约 6MB，适配 15MB 小 JFFS 分区机型）。
- 内置裁剪版静态 `Xray v26.11.9` 单核心与 `chinadns-ng 2025.08.09`，纯 POSIX `awk` + `sh` 原生解析 `VLESS Reality`、`VMess` 与 `Shadowsocks` Base64 订阅及单节点链接，支持每 6 小时自动静默同步热重载。
- 彻底清零路由器管理面板外部网络请求与滚动广告，原生适配 `ASUSWRT`、`ROG`、`TUF`、`TS` 四套路由器皮肤，支持软件中心免改脚本直接上传离线包。
- 提供 `https://merlinv2ray.com/sh` 单行 SSH 自动识机型安装、订阅导入、健康体检（`--doctor`）与保配置历史版本回退（`--rollback`），附正规 `::ILANG::v5.0::ENGINEERING_BOOK`（`books/BOOK.md`）与 Agent Skill。
- 上线五道无真机自动化校验门禁（软件中心免拦契约门、网络规则对称门、`qemu-user-static` 三架构实跑门、真 BusyBox `ash` 全流程沙盒门与零私货扫描门）。
