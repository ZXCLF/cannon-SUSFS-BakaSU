#!/usr/bin/env bash
# 编译内核
#
# 用法: bash scripts/build.sh [内核源码目录（默认 $HOME/cannon-kernel/kernel）] [make 目标（默认 Image.gz）]
# 前提: 已执行 scripts/setup_source.sh（补丁 + 配置就绪）并执行过 scripts/ensure_toolchain.sh
# 产物: <内核源码目录>/out/arch/arm64/boot/Image.gz

set -euo pipefail

KDIR="${1:-$HOME/cannon-kernel/kernel}"
TARGET="${2:-Image.gz}"
KDIR="$(cd "$KDIR" && pwd)"

export PATH="$HOME/kbuild/shim:/usr/lib/llvm-13/bin:$PATH"
export CCACHE_DIR="${CCACHE_DIR:-$KDIR/../.ccache}"

cd "$KDIR"
make -j"$(nproc)" O=out ARCH=arm64 \
  CC="ccache clang" \
  CROSS_COMPILE=aarch64-linux-gnu- \
  CLANG_TRIPLE=aarch64-linux-gnu- \
  LD=ld.lld STRIP=llvm-strip AS=clang AR=llvm-ar NM=llvm-nm \
  OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump \
  CONFIG_NO_ERROR_ON_MISMATCH=y \
  "$TARGET"

echo "==> $KDIR/out/arch/arm64/boot/$TARGET"