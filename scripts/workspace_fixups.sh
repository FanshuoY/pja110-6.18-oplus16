#!/usr/bin/env bash
# OnePlus's public GitHub drop lost every symlink whose target lies outside its own repo
# (upload artifact): e.g. arch/arm64/boot/dts/vendor -> qcom/opensource/devicetree and the
# kleaf hermetic-tools links. We rebuild them from the same-layout OnePlus 15 (sm8850)
# soc-repo / modules_and_devicetree repos (scripts/symlinks.tsv), and add the linkfiles that
# OnePlus's repo manifest creates (prebuilts -> build/prebuilts, gcc sysroot).
# Only restores a link when its target actually exists in the synced workspace.
# Usage: scripts/workspace_fixups.sh [WS_DIR]   (default: ./work)
set -euo pipefail

WS="${1:-$PWD/work}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TSV="$HERE/symlinks.tsv"
KP="$WS/kernel_platform"

# --- linkfiles from OnePlus's repo manifest (see OnePlusOSS/kernel_manifest) ---
mkdir -p "$KP/build/prebuilts"
ln -sfn "../../prebuilts/build-tools" "$KP/build/prebuilts/build-tools"
ln -sfn "../../prebuilts/kernel-build-tools" "$KP/build/prebuilts/kernel-build-tools"
ln -sfn "../../prebuilts/clang-tools" "$KP/build/prebuilts/clang-tools"
ln -sfn "../../prebuilts/gcc/linux-x86/host/x86_64-linux-glibc2.17-4.8/sysroot" "$KP/build/build-tools/sysroot"

# --- kleaf injects soc-repo/BUILD.dtc as BUILD.bazel of the qcom-dtc repo (external/qcom-dtc).
# AOSP platform/external/dtc ships its own BUILD.bazel, which makes the symlink collide
# ("File exists"). OnePlus's CLO dtc repo has no BUILD.bazel; drop it here.
rm -f "$KP/external/qcom-dtc/BUILD.bazel"

# --- @dtc is built from source (kleaf: dtc_from_sources forced on) out of external/qcom-dtc,
# using OnePlus's soc-repo/BUILD.dtc, which expects version_gen.h / version_non_gen.h in the
# source tree. AOSP platform/external/dtc only generates version_gen.h from its Makefile.
if [ -d "$KP/external/qcom-dtc" ]; then
  for h in version_gen.h version_non_gen.h; do
    if [ ! -e "$KP/external/qcom-dtc/$h" ]; then
      printf '#define DTC_VERSION "DTC 1.7.0-Android-build"\n' > "$KP/external/qcom-dtc/$h"
    fi
  done
fi

n=0; miss=0
while IFS=$'\t' read -r path target; do
  case "${path:-}" in ''|\#*) continue;; esac
  link="$WS/$path"
  if [ -e "$link" ] || [ -L "$link" ]; then continue; fi
  if [ -e "$(dirname "$link")/$target" ]; then
    mkdir -p "$(dirname "$link")"
    ln -sfn "$target" "$link"
    n=$((n + 1))
  else
    miss=$((miss + 1))
    echo "  [fixups] skip (target missing): $path -> $target"
  fi
done < "$TSV"

echo "[fixups] restored $n symlinks, skipped $miss (target missing)"
