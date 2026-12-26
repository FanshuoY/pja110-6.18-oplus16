#!/usr/bin/env bash
# Fetch the three OnePlus 16 official 6.18 repos at pinned commits and lay them out
# exactly like OnePlus's repo manifest does:
#   $OUT/kernel_platform/             android_kernel_modules_and_devicetree_oneplus_sm8975/kernel_platform
#   $OUT/vendor/                      android_kernel_modules_and_devicetree_oneplus_sm8975/vendor
#   $OUT/kernel_platform/common/      android_kernel_common_oneplus_sm8975
#   $OUT/kernel_platform/soc-repo/    android_kernel_oneplus_sm8975
# Usage: scripts/sync_sources.sh [OUT_DIR]   (default: ./work)
set -euo pipefail

OUT="${1:-$PWD/work}"
COMMON_REPO=OnePlusOSS/android_kernel_common_oneplus_sm8975
SOC_REPO=OnePlusOSS/android_kernel_oneplus_sm8975
DT_REPO=OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8975

COMMON_SHA=4c72a990def38daf1fdeff8a922be1879a2b2121
SOC_SHA=0e4693b7b87268a642ba1f36e2bc63b93612daf4
DT_SHA=b1a6ffbfd3a9feebc904fcbfbfd1226d2cd2b437

fetch() { # repo sha dest
  local repo=$1 sha=$2 dest=$3
  rm -rf "$dest"; mkdir -p "$dest"
  echo "[sync] $repo @ $sha -> $dest"
  curl -fsSL "https://codeload.github.com/$repo/tar.gz/$sha" | tar -xz -C "$dest" --strip-components=1
}

rm -rf "$OUT"; mkdir -p "$OUT"
fetch "$DT_REPO" "$DT_SHA" "$OUT"
fetch "$COMMON_REPO" "$COMMON_SHA" "$OUT/kernel_platform/common"
fetch "$SOC_REPO" "$SOC_SHA" "$OUT/kernel_platform/soc-repo"

echo "[sync] done:"
ls -la "$OUT" "$OUT/kernel_platform" | head -40
