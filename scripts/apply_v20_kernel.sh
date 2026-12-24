#!/usr/bin/env bash
# Apply Powkiddy V20 (Allwinner A133P / sun50iw10p1) Linux 6.6.98+ v0.22 patch series
# onto a clean lcdyk0517/a527.bsp.6.6 tree at commit:
#   c1c10676c75647debddcfa69bc245cfda5f983df
#
# Usage:
#   bash scripts/apply_v20_kernel.sh /path/to/a527.bsp.6.6 [/path/to/out] [--build-image]
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KSRC="${1:?usage: apply_v20_kernel.sh <kernel_source_dir> [out_dir] [--build-image]}"
OUT="${2:-$KSRC/../v20-linux66-out}"
BUILD_IMAGE=0
for a in "$@"; do
  [ "$a" = "--build-image" ] && BUILD_IMAGE=1
done

KSRC="$(cd "$KSRC" && pwd)"
cd "$KSRC"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

head_sha="$(git -C "$KSRC" rev-parse HEAD)"
if [ "$head_sha" != "c1c10676c75647debddcfa69bc245cfda5f983df" ]; then
  echo "WARNING: kernel HEAD is $head_sha (tested base is c1c10676c75647debddcfa69bc245cfda5f983df)" >&2
fi

# 1. SoC .dtsi files are verbatim copies from this BSP's 5.15 config dir;
#    board DTS is installed from this repo's single-source dts/ directory.
cp "$KSRC/bsp/configs/linux-5.15/sun50iw10p1.dtsi" \
   "$KSRC/arch/arm64/boot/dts/allwinner/sun50iw10p1.dtsi"
cp "$KSRC/bsp/configs/linux-5.15/sun50iw10p1-clk.dtsi" \
   "$KSRC/arch/arm64/boot/dts/allwinner/sun50iw10p1-clk.dtsi"
cp "$REPO_DIR/dts/sun50iw10p1-powkiddy-v20.dts" \
   "$KSRC/arch/arm64/boot/dts/allwinner/sun50iw10p1-powkiddy-v20.dts"

# 2. Apply the 5 non-overlapping patch files in order (0001 = DTS Makefile entry only).
for p in "$REPO_DIR"/patches/kernel-v0.22/000*.patch; do
  echo "Applying $(basename "$p")"
  git -C "$KSRC" apply --check "$p"
  git -C "$KSRC" apply "$p"
done

# 3. defconfig and generated header (needed by -I$(srctree)/bsp/include, e.g. ccu_common.c).
cp "$REPO_DIR/configs/sun50iw10p1_v20_defconfig" "$KSRC/arch/arm64/configs/sun50iw10p1_v20_defconfig"
cat > "$KSRC/bsp/include/sunxi-autogen.h" <<'EOF'
/* SPDX-License-Identifier: GPL-2.0 */
/* Minimal generated header for V20 A133P Linux 6.6 bring-up. */
#ifndef __SUNXI_AUTOGEN_H__
#define __SUNXI_AUTOGEN_H__
#define AW_BSP_VERSION "v20-a133-6.6-bringup"
#endif
EOF

export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-

make -C "$KSRC" O="$OUT" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- sun50iw10p1_v20_defconfig
make -C "$KSRC" O="$OUT" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j"$(nproc)" allwinner/sun50iw10p1-powkiddy-v20.dtb

DTB="$OUT/arch/arm64/boot/dts/allwinner/sun50iw10p1-powkiddy-v20.dtb"
echo "Built DTB: $DTB"
sha256sum "$DTB"
echo "8f09fb5f76d97a19b0b13416d3f40ce4ae45656953c73f7036b1cc803f7987c2  $DTB" | sha256sum -c -

if [ "$BUILD_IMAGE" -eq 1 ]; then
  make -C "$KSRC" O="$OUT" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- KBUILD_MODPOST_WARN=1 -j"$(nproc)" Image
  ls -l "$OUT/arch/arm64/boot/Image"
fi
