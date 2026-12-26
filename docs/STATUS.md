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
- 2026-12-26 run6（51928502666）：bazel 8.7.0 正常跑起来，但 bazel 分析失败：`no such target '//prebuilts/kernel-build-tools:mkbootimg'` —— CLO r81 的 BUILD.bazel 没有 mkbootimg/unpack_bootimg（OnePlus 16 kleaf 的 build/kernel/BUILD.bazel 引用），而 AOSP main-kernel-2026 的 BUILD.bazel 有这两个 target（文件在 linux_musl-x86/bin/）。
- 2026-12-26 纠错（run4 根因）：run4 的 `interrupt_map` 报错不是 AOSP kernel-build-tools 预置 dtc 的问题 —— 本机实测 AOSP main-kernel-2026 的 `linux_musl-x86/bin/dtc` 对 `-Wno-interrupt_map` rc=0。真正用的 dtc 是 kleaf 从源码编的：`bazel.MODULE.bazel` 把 repo `@dtc` 映射到 `external/qcom-dtc` + `soc-repo/BUILD.dtc`，且 `dtc_from_sources` 默认 True（`--nodtc_from_sources` 直接报错禁用）；CLO Qualcomm fork 所有分支都是 dtc 1.6.0（checks.c 无 interrupt_map）。→ 改 `external/qcom-dtc` 用 AOSP `platform/external/dtc`（main-kernel-2026，1.7.0，有 interrupt_map），fixups 里补 `version_gen.h`/`version_non_gen.h`（BUILD.dtc 需要，AOSP 只靠 Makefile 生成）。
- 2026-12-26 run7（待跑）：`prebuilts/kernel-build-tools` 回到 AOSP main-kernel-2026（BUILD target 全 + bazel 8.7.0 + musl dtc 1.7.0），qcom-dtc 换 AOSP dtc 1.7.0 源 + 版本头；workflow PATH/probe 改 linux_musl-x86。
- 2026-12-26 run7（51931321727）：探针确认 AOSP 预置 dtc 接受 `-Wno-interrupt_map`、qcom-dtc 源码（当时=AOSP 1.7.0）带 interrupt_map；但 bazel 编译 `@dtc` 立即失败：OnePlus `soc-repo/BUILD.dtc` 还定义了 `fdtoverlaymerge`（srcs 含 Qualcomm 专有 `fdtoverlaymerge.c`，调用 libfdt 的 `fdt_overlay_merge`），AOSP dtc 没有这两个东西。→ AOSP dtc 源码不可行。
- 2026-12-26 run8（待跑）：`external/qcom-dtc` 改回 CLO `kernel_platform/external/dtc@kernel.build.lnx.3.0.r50-rel`（自带 fdtoverlaymerge.c / fdt_overlay_merge / version_non_gen.h），并用 `patches/qcom-dtc-interrupt-map.patch` 从 dtc 1.7 回移 `interrupt_map` 检查（checks.c 增加 phandle_is_valid / is_multiple_of / check_interrupt_map + 注册表项；本机 gcc 编译 checks.o 通过、git apply --check 通过；r50-rel 与 c8 分支 checks.c 为同一 blob）。`prebuilts/kernel-build-tools` 维持 AOSP main-kernel-2026；fixups 自动打补丁。
- 2026-12-26 rawdump 冒烟步骤已加入 m0-build.yml（构建成功后在同一 bazel 缓存上 `//rawdump_log:rawdump_log`，`kernel_module` 对 `//common:kernel_aarch64`，源码固定从 NikoRurQwQRuaaMeow/chirunoneko_kernel_rawdump_log_debug-modules 拉取）；BUILD.bazel 在 `m0/rawdump_log/BUILD.bazel`。待 run8 结果后由下一次运行验证。
- 2026-12-26 run8（51932547786）：dtc/fdtoverlaymerge 已能编译，构建推进 66 分钟，在 vendor DDK 模块 `//vendor/oplus/kernel/mm:art16k_perf_oplus_bsp_dynamic_readahead` 失败：缺 `linux/osi_healthinfo.h`。对照 sm8850 全部 40 条 soc-repo 符号链接补齐 TSV（新增 16 条，其中 `include/linux/osi_healthinfo.h` 目标修正为 sm8975 实际路径 `vendor/oplus/kernel/cpu/sched/sched_assist/osi_healthinfo.h`；另有 bindings/dtc include-prefixes/dummy-tools 等）；另 59 条 sm8850 dt 仓库链接（charger v1 / audio codecs 等）在 sm8975 已无对应目录，跳过。run9 待跑（含 rawdump_log.ko 冒烟步骤）。
