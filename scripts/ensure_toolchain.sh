#!/usr/bin/env bash
# 补齐 Ubuntu 22.04 下的内核编译工具链：
#   clang-13 / lld-13 / llvm-13 / aarch64-linux-gnu-gcc / bc / ccache / make / gzip
# 并重建 $HOME/kbuild/shim 里的 clang -> clang-13 等软链（内核 Makefile 要求 CC=clang）
# 用法: bash scripts/ensure_toolchain.sh
# 特性: 幂等；工具链完整时直接退出，不触发 apt

set -u

SHIM="${SHIM_DIR:-$HOME/kbuild/shim}"

# 必需命令 -> apt 包名
declare -A PKG_OF=(
  [clang-13]=clang-13
  [ld.lld-13]=lld-13
  [llvm-ar-13]=llvm-13
  [llvm-nm-13]=llvm-13
  [llvm-objcopy-13]=llvm-13
  [llvm-objdump-13]=llvm-13
  [llvm-strip-13]=llvm-13
  [llvm-readelf-13]=llvm-13
  [aarch64-linux-gnu-gcc]=gcc-aarch64-linux-gnu
  [bc]=bc
  [make]=make
  [gzip]=gzip
  [ccache]=ccache
)

missing_bins=()
missing_pkgs=()

for bin in "${!PKG_OF[@]}"; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    missing_bins+=("$bin")
    pkg="${PKG_OF[$bin]}"
    case " ${missing_pkgs[*]:-} " in
      *" $pkg "*) ;;
      *) missing_pkgs+=("$pkg") ;;
    esac
  fi
done

if [ ${#missing_bins[@]} -gt 0 ]; then
  echo "[ensure_toolchain] 缺失工具: ${missing_bins[*]}"
  echo "[ensure_toolchain] 需要安装: ${missing_pkgs[*]}"
  export DEBIAN_FRONTEND=noninteractive
  sudo mkdir -p /var/lib/apt/lists/partial /var/cache/apt/archives/partial
  sudo apt-get update -qq || { echo "[ensure_toolchain] apt update 失败"; exit 1; }
  sudo apt-get install -y -qq "${missing_pkgs[@]}" || { echo "[ensure_toolchain] 安装失败"; exit 1; }
  fail=0
  for bin in "${missing_bins[@]}"; do
    command -v "$bin" >/dev/null 2>&1 || { echo "[ensure_toolchain] 仍缺失: $bin"; fail=1; }
  done
  [ $fail -eq 0 ] && echo "[ensure_toolchain] 工具链已恢复"
else
  echo "[ensure_toolchain] 工具链完整"
fi

# 修复 shim 软链 (指向 /usr/bin/*-13)
mkdir -p "$SHIM"
declare -A SHIM_MAP=(
  [clang]=clang-13
  [ld.lld]=ld.lld-13
  [llvm-ar]=llvm-ar-13
  [ar]=llvm-ar-13
  [llvm-nm]=llvm-nm-13
  [nm]=llvm-nm-13
  [llvm-objcopy]=llvm-objcopy-13
  [objcopy]=llvm-objcopy-13
  [llvm-objdump]=llvm-objdump-13
  [objdump]=llvm-objdump-13
  [llvm-strip]=llvm-strip-13
  [llvm-readelf]=llvm-readelf-13
)
shim_fixed=0
for name in "${!SHIM_MAP[@]}"; do
  target="/usr/bin/${SHIM_MAP[$name]}"
  link="$SHIM/$name"
  if [ ! -x "$link" ] || [ ! -e "$link" ]; then
    ln -sfn "$target" "$link"
    shim_fixed=$((shim_fixed+1))
  fi
done
[ $shim_fixed -gt 0 ] && echo "[ensure_toolchain] 重建 shim 软链 $shim_fixed 个"

exit 0