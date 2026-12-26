# 进度

## M0 —— 工作区 + Actions 原样构建一加 16（门槛）
- [x] 建立仓库，写入方案与同步脚本（sync_sources.sh）
- [x] Actions 探测 AOSP 依赖可达性：android.googlesource.com 在 Actions 可达（kernel/manifest 有 common-android17-6.18；kernel/common 有 android17-6.18）
- [x] 组装工作区（sync_sources.sh，按 repo manifest 布局：work/kernel_platform/{common,soc-repo} + work/vendor）
- [x] 补齐 prebuilts / external 依赖（fetch_aosp_deps.sh，来源 AOSP manifest default.xml）
- [ ] 原样构建一加 16 art 变体（m0-build.yml 已提交，待跑通）
- [ ] rawdump_log.ko 冒烟编译

## 日志
- 2026-12-26：仓库建立（FanshuoY/pja110-6.18-oplus16），M0 开工。
- 2026-12-26：Actions 探测通过（googlesource 可达）；对照 OnePlusOSS/kernel_manifest（sm8850 分支）确认 prebuilts/external 布局；提交 m0-build.yml 首次构建。
- 2026-12-26 run1（51916849639）：AOSP 依赖拉取成功（~5 分钟）；bazel 加载 `soc-repo` 失败 —— 一加16 公开仓库丢了指向仓库外的符号链接（如 `soc-repo/arch/arm64/boot/dts/vendor -> qcom/opensource/devicetree`、kleaf hermetic tools）。对照一加15(sm8850)同位置仓库整理出 141 条可恢复链接 → `scripts/symlinks.tsv` + `scripts/workspace_fixups.sh`。
- 2026-12-26 run2（51917853867）：fixups 恢复 101 条链接（40 条目标在一加16 树里不存在，跳过）；bazel 分析推进，报 `external/qcom-dtc/BUILD.bazel` 与 kleaf 注入的 `soc-repo/BUILD.dtc` 冲突（File exists）→ fixups 里删除 AOSP dtc 自带 BUILD.bazel。
- 2026-12-26 run3（51918716626）：bazel 分析通过，开始编译；qcom-dtc 编译报缺 `version_non_gen.h` —— 一加16 的 `soc-repo/BUILD.dtc` 对应的是 Qualcomm dtc 分支（含 version_non_gen.h、无 BUILD.bazel，一加15 manifest 即用 CLO `kernel_platform/external/dtc`）。已改为从 CodeLinaro `kernel.build.lnx.3.0.r50-rel` 拉取 qcom-dtc（本机实测可达，含该头文件）。
- 2026-12-26 run4（51919750251）：编译推进到 10,465/11,444 actions（约 27 分钟），在 common 内核 DTBO 处失败：dtc 报 `Unrecognized check name "interrupt_map"`。根因：AOSP main-kernel-2026 的 kernel-build-tools 里的 dtc 不支持该 check，且缺 lz4/avbtool/pahole/mkdtimg 等 27 个工具。改为按一加 manifest 用 CLO `kernel/prebuilts/build-tools@ks-kernel.lnx.5.0.r81-rel`（实测 dtc 1.7.0，支持 -Wno-interrupt_map，工具齐全）。
- 2026-12-26 run5（51927443158）：换成 CLO kernel-build-tools 后，bazel 加载报 `name 'set' is not defined`（kernel_modules_install.bzl:106）。原因：CLO r81 自带 bazel **8.0.0**，太旧；AOSP main-kernel-2026 的是 **8.7.0**（run4 验证可用）。修复：保留 CLO 的 dtc/工具，仅把 AOSP 的 `bazel/` 目录覆盖进 `prebuilts/kernel-build-tools/bazel`。
