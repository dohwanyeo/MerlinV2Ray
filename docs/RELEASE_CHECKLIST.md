# 发版前检查清单 / Pre-Release Tagging Checklist

在构建七平台离线包并推送新正式标签（`v*`，例如 `v1.0.16`）之前，必须逐项完成以下同步与门禁核对：

1. **同步插件版本号与终端故障上报钩子版本常量（`S-7` 必做项）**：
   - 更新 `plugin/merlinray/version` 为新版本号。
   - 同步更新 `plugin/merlinray/install.sh` 与 `sh/install.sh` 中 `mr_maybe_report_failure` 的默认版本兜底常量（例如将 `1.0.15` 更新为新版本号），确保线上 `merlinv2ray.com/sh` 与离线安装包上报的 `version` 字段与新标签一致。
2. **执行七平台双轮确定性构建与 RSA-2048 签名**：
   - 在 Linux 构建环境运行 `bash scripts/build_packages.sh` 自动刷新 `data/release_manifest.json`、`RELEASE_NOTES.md`、`README*` 与 `site/src/data/copy.ts` 体积区间。
3. **跑通五道自动化门禁**：
   - 确认 `python3 tests/run_all_gates.py --with-dist`、`tests/qemu_elf_gate.sh` 与 `tests/sandbox_ash_e2e.sh`（含第 34 组无 TTY 零外联与 20 秒超时按 `N` 零外联回归）全部通过，并将 `CHANGELOG.md`、`.zenodo.json`、`CITATION.cff` 日期更新为发版当日 ISO 日期。
