# PJA110 6.18 —— 以 OnePlus 16 官方 6.18 源码为底

OnePlus Ace 2 Pro（PJA110，SM8550 / kalama）的 Linux 6.18 移植仓库。

**路线**：以 OnePlus 16 官方开源的 6.18 三仓库为唯一底座，把 PJA110 当作这个平台（SM8975 / art / alor）上的**新增 kalama 设备变体**来加；不复用此前任何仓库、脚本或产物。

## 底座（固定 commit，分支 `oneplus/sm8975_c_17.0_oneplus_16`）

| 仓库 | 内容 | commit |
|---|---|---|
| OnePlusOSS/android_kernel_common_oneplus_sm8975 | GKI common（6.18.21） | `4c72a990def38daf1fdeff8a922be1879a2b2121` |
| OnePlusOSS/android_kernel_oneplus_sm8975 | soc-repo / msm-kernel（平台 art） | `0e4693b7b87268a642ba1f36e2bc63b93612daf4` |
| OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8975 | kernel_platform + vendor | `b1a6ffbfd3a9feebc904fcbfbfd1226d2cd2b437` |

## 目录

- `docs/PLAN.md` —— 完整方案（路线、阶段、验收、风险）
- `docs/STATUS.md` —— 当前进度与日志
- `scripts/sync_sources.sh` —— 拉取三个官方仓库，按一加 16 repo manifest 的布局平铺成工作区 `work/`
- `scripts/fetch_aosp_deps.sh` —— 按 AOSP `kernel/manifest`（`common-android17-6.18`）拉取 kleaf 需要的 prebuilts / external
- `.github/workflows/m0-build.yml` —— GitHub Actions 原样构建（`art perf`）

## 当前阶段

**M0**：在 GitHub Actions 里原样复现一加 16（art 变体）构建，并冒烟编译 rawdump_log 观测模块。详见 `docs/STATUS.md`。
