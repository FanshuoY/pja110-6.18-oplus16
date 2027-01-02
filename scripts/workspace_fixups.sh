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

# --- @dtc is built from source (kleaf: dtc_from_sources forced on) out of external/qcom-dtc
# (Qualcomm's dtc fork) using OnePlus's soc-repo/BUILD.dtc. The fork is dtc 1.6.0 and does not
# know the `interrupt_map` check that common's Makefile.dtbs disables (-Wno-interrupt_map), so
# backport the check from dtc 1.7 (see patches/qcom-dtc-interrupt-map.patch).
DTC_PATCH="$HERE/../patches/qcom-dtc-interrupt-map.patch"
if [ -d "$KP/external/qcom-dtc" ] && ! grep -q 'WARNING(interrupt_map' "$KP/external/qcom-dtc/checks.c" 2>/dev/null; then
  git -C "$KP/external/qcom-dtc" apply "$DTC_PATCH" 2>/dev/null     || patch -p1 -d "$KP/external/qcom-dtc" < "$DTC_PATCH"
  echo "[fixups] qcom-dtc: backported interrupt_map check"
fi

# --- rawdump_log.ko needs two VFS exports that exist in common source
# (EXPORT_SYMBOL_NS(filp_open, "ANDROID_GKI_VFS_...") / EXPORT_SYMBOL_GPL(__kernel_write)) but are
# dropped from the built vmlinux: trim_nonlisted_kmi=True + UNUSED_KSYMS_WHITELIST comes from
# common/gki/aarch64/symbols/* and neither symbol is listed there (modpost: undefined!).
# Whitelist both in the vendor (oplus) symbol list so the kernel keeps the exports.
SYM="$KP/common/gki/aarch64/symbols/oplus"
if [ -f "$SYM" ]; then
  for s in filp_open __kernel_write; do
    grep -qE "^[[:space:]]+$s\$" "$SYM" || printf '  %s\n' "$s" >> "$SYM"
  done
  echo "[fixups] KMI symbol list: whitelisted filp_open __kernel_write"
fi

n=0; miss=0
while IFS=$'\t' read -r path target; do
  case "${path:-}" in ''|\#*) continue;; esac
  link="$WS/$path"
  if [ -e "$link" ] || [ -L "$link" ]; then continue; fi
  # Resolve the target lexically (realpath -m): the link's parent dir may not exist
  # yet -- OnePlus's GitHub tarball drops symlink-only directories such as
  # include/soc/oplus -- so a plain `[ -e dirname/target ]` fails on the ".." parts.
  resolved="$(realpath -m "$(dirname "$link")/$target")"
  if [ -e "$resolved" ] || [ -L "$resolved" ]; then
    mkdir -p "$(dirname "$link")"
    ln -sfn "$target" "$link"
    n=$((n + 1))
  else
    miss=$((miss + 1))
    echo "  [fixups] skip (target missing): $path -> $target"
  fi
done < "$TSV"

echo "[fixups] restored $n symlinks, skipped $miss (target missing)"
