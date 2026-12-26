#!/usr/bin/env bash
# Fetch AOSP prebuilts / external projects needed by the OnePlus 16 6.18 kleaf build.
# Source of truth: AOSP kernel/manifest branch common-android17-6.18 (default.xml).
# Everything lands inside $WS/kernel_platform (same layout as OnePlus's own manifest).
# Usage: scripts/fetch_aosp_deps.sh [WS_DIR]   (default: ./work)
set -euo pipefail

WS="${1:-$PWD/work}"
KP="$WS/kernel_platform"
GS=https://android.googlesource.com
CLO=https://git.codelinaro.org/clo/la
# CodeLinaro (Qualcomm) sources, same as OnePlus's own repo manifest:
#   qcom-dtc  : OnePlus 16's soc-repo/BUILD.dtc expects Qualcomm's dtc fork (version_non_gen.h, no BUILD.bazel)
#   kernel-build-tools : full tool set (lz4/avbtool/pahole/mkdtimg/...) + dtc 1.7.0 that supports -Wno-interrupt_map
QCOM_DTC_BRANCH="${QCOM_DTC_BRANCH:-kernel.build.lnx.3.0.r50-rel}"
QCOM_KBT_BRANCH="${QCOM_KBT_BRANCH:-ks-kernel.lnx.5.0.r81-rel}"
JOBS="${JOBS:-4}"
BR_TRY=("${AOSP_BRANCH:-main-kernel-2026}" "")

clone_one() { # name dest_rel
  local name=$1 rel=$2 dest="$KP/$2"
  if [ -d "$dest/.git" ]; then echo "[deps] skip $rel"; return 0; fi
  rm -rf "$dest"; mkdir -p "$(dirname "$dest")"
  local br
  if [[ "$name" == clo:* ]]; then
    local rest="${name#clo:}" cname="${name#clo:}" cbr=""
    if [[ "$rest" == *@* ]]; then cname="${rest%@*}"; cbr="${rest#*@}"; fi
    if git clone -q --depth 1 -b "$cbr" "$CLO/$cname" "$dest" 2>/dev/null; then
      echo "[deps] $rel <- clo:$cname@$cbr"; return 0
    fi
    rm -rf "$dest"
    echo "[deps] FAILED clo:$cname@$cbr -> $rel" >&2; return 1
  fi
  for br in "${BR_TRY[@]}"; do
    if [ -n "$br" ]; then
      if git clone -q --depth 1 -b "$br" "$GS/$name" "$dest" 2>/dev/null; then echo "[deps] $rel <- $name@$br"; return 0; fi
    else
      if git clone -q --depth 1 "$GS/$name" "$dest" 2>/dev/null; then echo "[deps] $rel <- $name@HEAD"; return 0; fi
    fi
    rm -rf "$dest"
  done
  echo "[deps] FAILED $name -> $rel" >&2
  return 1
}

DEPS=(
  # ---- prebuilts ----
  "platform/prebuilts/clang/host/linux-x86 prebuilts/clang/host/linux-x86"
  "platform/prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8 prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8"
  "platform/prebuilts/build-tools prebuilts/build-tools"
  "platform/prebuilts/clang-tools prebuilts/clang-tools"
  "clo:kernel/prebuilts/build-tools@${QCOM_KBT_BRANCH} prebuilts/kernel-build-tools"
  "platform/prebuilts/rust-toolchain/linux-x86 prebuilts/rust-toolchain/linux-x86"
  "toolchain/prebuilts/ndk/r27 prebuilts/ndk-r27"
  "platform/prebuilts/jdk/jdk11 prebuilts/jdk/jdk11"
  "platform/prebuilts/jdk/jdk21 prebuilts/jdk/jdk21"
  "platform/system/tools/mkbootimg tools/mkbootimg"
  # ---- external (local_path_override deps of kleaf MODULE.bazel) ----
  "platform/external/argp-standalone external/argp-standalone"
  "platform/external/avb external/avb"
  "platform/external/dwarves external/dwarves"
  "clo:kernel_platform/external/dtc@${QCOM_DTC_BRANCH} external/qcom-dtc"
  "platform/external/libcap external/libcap"
  "platform/external/libcap-ng external/libcap-ng"
  "platform/external/lz4 external/lz4"
  "platform/external/obstack external/obstack"
  "platform/external/toybox external/toybox"
  "platform/external/zlib external/zlib"
  "platform/external/zopfli external/zopfli"
  "platform/external/pigz external/pigz"
  "platform/external/kmod external/kmod"
  "platform/external/zstd external/zstd"
  "platform/external/python/absl-py external/python/absl-py"
  "platform/external/bazel-contrib-bazel_features external/bazel-contrib-bazel_features"
  "platform/external/bazel-skylib external/bazel-skylib"
  "platform/external/bazel-contrib-supply-chain external/bazel-contrib-supply-chain"
  "platform/external/bazelbuild-platforms external/bazelbuild-platforms"
  "platform/external/bazelbuild-rules_cc external/bazelbuild-rules_cc"
  "platform/external/bazel-contrib-rules_devicetree external/bazel-contrib-rules_devicetree"
  "platform/external/bazelbuild-rules_license external/bazelbuild-rules_license"
  "platform/external/bazelbuild-rules_pkg external/bazelbuild-rules_pkg"
  "platform/external/bazelbuild-rules_python external/bazelbuild-rules_python"
  "platform/external/bazelbuild-rules_shell external/bazelbuild-rules_shell"
  "platform/external/bazelbuild-rules_rust external/bazelbuild-rules_rust"
  "platform/external/bazelbuild-bazel-central-registry external/bazelbuild-bazel-central-registry"
)

pids=()
fail=0
for spec in "${DEPS[@]}"; do
  set -- $spec
  clone_one "$1" "$2" &
  pids+=($!)
  while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 2; done
done
for p in "${pids[@]}"; do wait "$p" || fail=1; done
if [ "$fail" != 0 ]; then echo "[deps] some deps failed" >&2; exit 1; fi

# --- bazel binary: CLO kernel-build-tools ships bazel 8.0.0, too old for OnePlus 16 kleaf
# (Starlark `set` is not defined). AOSP main-kernel-2026 kernel-build-tools ships 8.7.0,
# which run4 proved works. Overlay only the bazel/ directory, keep CLO's tools/dtc.
AUX="$WS/.aux/aosp-kernel-build-tools"
rm -rf "$AUX"
if ! git clone -q --depth 1 -b "${AOSP_KBT_BRANCH:-main-kernel-2026}" "$GS/kernel/prebuilts/build-tools" "$AUX" 2>/dev/null; then
  git clone -q --depth 1 "$GS/kernel/prebuilts/build-tools" "$AUX"
fi
rm -rf "$KP/prebuilts/kernel-build-tools/bazel"
cp -a "$AUX/bazel" "$KP/prebuilts/kernel-build-tools/bazel"
echo "[deps] bazel overlay: $("$KP/prebuilts/kernel-build-tools/bazel/linux-x86_64/bazel" --version 2>&1 | head -1)"

echo "[deps] all fetched; size:"
du -sh "$KP/prebuilts" "$KP/external" 2>/dev/null || true
