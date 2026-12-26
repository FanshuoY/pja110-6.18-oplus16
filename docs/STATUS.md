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
