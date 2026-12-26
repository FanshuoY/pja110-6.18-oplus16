# PJA110 Linux 6.18 移植方案（新路线：一加 16 官方 6.18 平台为底）

> 2026-12-26 · 待确认后执行
> 默认目标设备：一加 Ace 2 Pro（PJA110，SM8550 kalama，原厂 5.15.180 + ColorOS 16 / Android 16）

## 1. 目标

- 让 PJA110 跑上 Linux 6.18：**以一加 16 官方开源的 6.18 源码为唯一底座**，PJA110 作为这个平台上的新增设备变体。
- 不继承此前任何仓库、脚本、产物；新工作区、新仓库，从 3 个官方仓库原样 clone 起步，能不改 OnePlus 代码就不改。
- 首期不做 root，不动分区表；相机、指纹、NFC、无线等后置。

## 2. 新路线一句话

**一加 16 官方 6.18 的整套代码（common + soc-repo + kernel_platform/vendor + 官方 Bazel/Kleaf 构建脚本）原样当底座，只给 PJA110 新增：kalama 平台配置、xigua 设备树、模块清单、打包目标。**

依据：一加 16 的 vendor 树（6.18）里仍保留着 kalama（SM8550）的编译配置（显示、GPU、音频、相机、mm），common 6.18 树里自带主线 SM8550 驱动，OPlus 6.18 驱动树里连 PJA110 的触控 IC（Synaptics S3910）都有 —— 一加 16 这套 6.18 源码本身就覆盖了大部分老平台的可编译代码。

## 3. 已核实的一加 16 源码现状（12/24–25 上传）

三个仓库，都只有一条分支 `oneplus/sm8975_c_17.0_oneplus_16`：

| 仓库 | 内容 | 版本 / commit |
|---|---|---|
| OnePlusOSS/android_kernel_common_oneplus_sm8975 | GKI common 树 | Makefile **6.18.21**；`bazel/constants.scl`: `BRANCH="android17-6.18"`、`KMI_GENERATION=5`、`CLANG_VERSION="r584948c"`；commit `4c72a990…` |
| OnePlusOSS/android_kernel_oneplus_sm8975 | soc-repo（msm-kernel） | Makefile 写 6.11.0（占位）；平台代号 **art**（DTS 侧 alor），变体 `art`（perf / consolidate），`build.config.msm.art` 存在；commit `0e4693b7…` |
| OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8975 | kernel_platform + vendor | Bazel 工作区（build/、oplus/ 构建脚本、qcom/opensource/devicetree）+ vendor（qcom/opensource 30 个模块源码、oplus/kernel 2347 文件、qcom/proprietary 预编译）；一加 16 设备名 **pokemon-25825**；commit `b1a6ffbf…` |

目录拼法（仓库内的 symlink 已写死）：

```
<root>/
├── common/            ← android_kernel_common_oneplus_sm8975
├── soc-repo/          ← android_kernel_oneplus_sm8975
├── kernel_platform/   ← modules_and_devicetree 仓库 /kernel_platform
└── vendor/            ← modules_and_devicetree 仓库 /vendor
```

（kernel_platform/WORKSPACE → soc-repo/bazel.WORKSPACE；.source_date_epoch_dir → common；vendor → ../vendor；soc-repo/build.config.constants → ../common/bazel/constants.scl）

**6.18 树里已有的 SM8550（kalama）资源（逐目录核实过）：**

- common 6.18 主线驱动：`gcc-sm8550`、`dispcc/gpucc/camcc/videocc/tcsrcc-sm8550`、`pinctrl-sm8550`、`interconnect/sm8550`、`dpu_9_0_sm8550`、`sm8550.dtsi`、对应 dt-bindings
- vendor 6.18 带 kalama 配置的模块：display-drivers（`gki_kalamadisp*.conf`）、graphics-kernel（`gki_kalama.conf`）、audio-kernel（`kalama.c` / `kalama.bzl` / `kalamaauto.conf`）、camera-kernel（`kalama.mk`）、mm-drivers（`kalamammdrivers.conf`）；camera / mmrm / video / eva / data 的 kalama devicetree
- OPlus 6.18 驱动：touchpanel 里已有 **Synaptics S3910**（PJA110 同款）
- 缺的：soc-repo 没有 kalama 平台配置（无 `build.config.msm.kalama`）；wlan / bt / video / data 没有 kalama 配置（后置项）

## 4. 分阶段计划

### M0 — 组装工作区 + 原样构建一加 16（门槛阶段）

1. 新建干净工作区：3 个官方仓库按上表平铺，固定到上述 commit。
2. 补齐构建所需 AOSP prebuilts（clang r584948c、jdk21、build-tools、kernel-build-tools、bazel 等，按 constants.scl 版本）。
3. 用一加 16 官方入口原样构建 `art` 变体（`build.config.msm.art` + `kernel_platform/oplus/build/oplus_build_*.sh` / `prepare_vendor.sh`），设备 pokemon。
4. 产出：Image、vendor_boot、vendor_dlkm、dtbo 等镜像。
5. **验收：原样编过且产物齐全。这是整条路线的门槛；过不了就停下报告，不硬推。**
6. 顺手做一次冒烟：用编出的 6.18.21 构建目录编 rawdump_log.ko（见 4.1），确认观测件能挂上。

### M1 — 新增 PJA110 设备变体（kalama）

在不改 OnePlus 公共代码的前提下新增：

- 平台配置：`build.config.msm.kalama`（照 art 写）+ `configs/kalama_perf.bzl` / `kalama_consolidate.bzl`（= 一加 16 的 oplus 通用配置 + 主线 SM8550 驱动开关 + 16 树里 vendor kalama 配置）
- 设备树：`kernel_platform/qcom/opensource/devicetree/oplus/pja110*`，以 16 的 alor 结构为模板，把 OnePlusOSS sm8550 的 xigua 5.15 DTS 迁到 6.18 binding
- 模块清单：参考 pokemon 的 vendor_boot / vendor_dlkm 清单（`local_add_vendor_boot.txt` / `local_add_vendor_dlkm.txt` 机制），把 SM8975 专属 ko 换成 kalama 需要的

驱动/模块来源优先级（能不从 16 树外面拿就不拿）：

1. 一加 16 common 6.18 内置的主线 SM8550 驱动（时钟、GPIO、ICC、UFS、PHY、DPU、GPU、PMIC、USB…）
2. 一加 16 vendor 6.18 且带 kalama 配置的模块：display、graphics、audio、camera、mm
3. 一加 16 vendor/oplus/kernel 的 6.18 OPlus 模块（触控 S3910 已有；charger、thermal 等按 PJA110 的 DT 配）
4. 仍缺口的，才回 OnePlusOSS sm8550（5.15）拿（xigua DTS、panel 参数等少量）

### M2 — 产出首套 PJA110 6.18 镜像

同一套 Bazel 流程，产出 boot / vendor_boot / dtbo / vendor_dlkm。

### M3 — 首次上机

备份不变；`fastboot boot` 或临时刷 boot_a，按现象迭代。观测以 rawdump_log（见 4.1）为主，splash 阶段灯为辅；原厂 pstore/ramoops 在 PJA110 上不可靠（pstore 读不到、硬复位丢 RAM）。

### M4 — 迭代到可进系统

按失败点逐个补：first-stage 模块 → UFS → 显示 / GPU → 触控 / 充电 → init → 桌面。每轮只动一个变量。

### 4.1 观测通道：rawdump_log（用户提供，已核对）

- 仓库：https://github.com/NikoRurQwQRuaaMeow/chirunoneko_kernel_rawdump_log_debug-modules （GPL-2.0，单 commit 9d84203）
- 作用：把 printk 日志写到裸分区（slot 0/1 两份整份副本 + slot 2 卡顿副本 + 4 KB 环形区），panic/oops 时补写日志尾巴，跨重启保留；支持第一阶段模块加载（vendor_boot ramdisk 的 modules.load）；`/proc/net/rawdump_log` 无 root 可读；`tools/pull_rawdump.sh` + `rawdump_read.py` 读回。
- 适配性：按 6.18 编写（`bdev_file_open_by_*`、`file_bdev`、字符串形式 `MODULE_IMPORT_NS("ANDROID_GKI_VFS_...")`），作者测试于小米 13 Ultra（SM8550）+ android17-6.18 —— 与我们的 6.18.21 基线同代同平台。
- 在新路线里的用法：
  - M2：对 6.18 构建目录做 out-of-tree 编译出 `rawdump_log.ko`（不改 OnePlus 源码；Kleaf 下不便就走 in-tree 新文件挂载）
  - M3：作为 first-stage 模块塞进 vendor_boot（走一加 16 的 `kernel_platform/oplus/prebuild/local_add_vendor_boot.txt` 机制），`modules.load` 放靠前，参数写 `modules.options`：`log_part=rawdump log_from=metadata log_start_ms=300 log_poll_ms=20 log_every_ms=2000 log_slot_kb=4096 log_buf_kb=4096 log_ring_kb=131072 log_ring_ms=20 log_ring_keep_kb=32768 log_ring_batch=24 log_stall_ms=5000`（3×4 MB + 128 MB = 140 MB，PJA110 的 rawdump 为 256 MiB）
  - 读回：重启回原厂系统（已有 KSU root）跑 `tools/pull_rawdump.sh rawdump crash.txt`；或 6.18 能起来时 `cat /proc/net/rawdump_log`
- 注意：会覆盖 rawdump 分区原厂崩溃转储内容（仅影响官方转储，不影响开机）；绝不可指向 userdata / metadata / persist / misc；`log_from=metadata` 需确认 PJA110 有 metadata 分区（没有就换一个 by-name 分区）。

## 5. 验收标准

| 阶段 | 通过标准 |
|---|---|
| M0 | 一加 16 原样构建成功，产物齐全 |
| M1 | PJA110 变体配置能被构建系统识别并编译通过 |
| M2 | 产出 PJA110 boot / vendor_boot / dtbo / vendor_dlkm |
| M3 | 设备上电后能进到内核并留下可读日志（屏幕或 pstore） |
| M4 | 过 first-stage、挂上 rootfs、看到开机画面 / 进系统 |

## 6. 主要风险

1. **soc-repo 没有 kalama 平台包** —— DTS 迁移 + 平台配置是最大工作量。
2. 16 树 vendor 的 kalama 配置能不能真编过，要 M1 实测。
3. wlan / bt / video / data 无 kalama 配置 → 不影响首启，后置。
4. 原厂 Android 16 vendor 与 android17-6.18（KMI gen 5）的兼容：原厂 5.15 的 .ko 不能再用，全部由 6.18 重编模块替换。
5. AOSP prebuilts（clang r584948c 等）可获取性未验证；CI 构建耗时/体积可能较大（此前 Kleaf 约 1700s）。
6. 若 M0 原样构建都过不了，立即停下复核，不进入 M1。

## 7. 待确认

1. 目标设备仍是 PJA110（一加 Ace 2 Pro）？
2. 新仓库计划建成公开仓库（例如 `FanshuoY/pja110-6.18-oplus16`），是否 OK？
3. 确认后从 M0 开始。