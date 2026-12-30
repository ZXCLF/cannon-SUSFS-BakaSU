#!/usr/bin/env bash
# 拉取内核源码 + 接入 BakaSU + 打补丁 + 生成 .config
#
# 用法: bash scripts/setup_source.sh [工作目录，默认 $HOME/cannon-kernel]
#
# 完成后目录结构:
#   <工作目录>/kernel/            小米开源内核 cannon-r-oss（已打补丁）
#   <工作目录>/kernel/drivers/kernelsu -> <工作目录>/BakaSU/kernel（软链）
#   <工作目录>/BakaSU/            BakaSU 源码
#   <工作目录>/kernel/out/.config 已应用 configs/cannon-susfs.fragment 的最终配置

set -euo pipefail

WORKDIR="${1:-$HOME/cannon-kernel}"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

XIAOMI_REPO="https://github.com/MiCode/Xiaomi_Kernel_OpenSource.git"
XIAOMI_BRANCH="cannon-r-oss"
XIAOMI_COMMIT="30fa96c92283939e51c2cf5231d7829bc4c6c66e"

BAKASU_REPO="https://github.com/Baka-SU/BakaSU.git"
BAKASU_BRANCH="main"
BAKASU_COMMIT="745447ad6bb3feb17175677231374aa186110ea1"

PATCH="$REPO/patches/cannon-4.14.186-susfs-bakasu.patch"
FRAGMENT="$REPO/configs/cannon-susfs.fragment"

mkdir -p "$WORKDIR"
cd "$WORKDIR"

# 1) 小米开源内核（cannon-r-oss，Linux 4.14.186）
if [ ! -d kernel/.git ]; then
  git clone --depth 1 --single-branch --branch "$XIAOMI_BRANCH" "$XIAOMI_REPO" kernel
fi
HEAD_SHA="$(git -C kernel rev-parse HEAD)"
if [ "$HEAD_SHA" != "$XIAOMI_COMMIT" ]; then
  echo "[!] kernel HEAD=$HEAD_SHA 与期望的 $XIAOMI_COMMIT 不一致（补丁可能仍可应用，但请留意）"
fi

# 2) BakaSU（内核侧代码在 kernel/ 子目录）
if [ ! -d BakaSU/.git ]; then
  git clone --depth 1 --single-branch --branch "$BAKASU_BRANCH" "$BAKASU_REPO" BakaSU
fi
if [ "$(git -C BakaSU rev-parse HEAD)" != "$BAKASU_COMMIT" ]; then
  git -C BakaSU fetch --depth 1 origin "$BAKASU_COMMIT"
  git -C BakaSU checkout --detach FETCH_HEAD
fi

# 3) 把 BakaSU/kernel 挂到内核树的 drivers/kernelsu
ln -sfn "$WORKDIR/BakaSU/kernel" kernel/drivers/kernelsu

# 4) 打补丁（幂等：已应用过则跳过）
if git -C kernel apply --reverse --check "$PATCH" 2>/dev/null; then
  echo "[setup] 补丁已在源码树中，跳过"
elif git -C kernel apply --check "$PATCH" 2>/dev/null; then
  git -C kernel apply "$PATCH"
  echo "[setup] 补丁已应用"
else
  echo "[setup] 补丁无法应用：kernel 源码树状态不符"; exit 1
fi

# 5) 接入 NoMount（built-in：fs/nomount + fs/Makefile + fs/Kconfig）
bash "$REPO/scripts/integrate_nomount.sh" "$WORKDIR/kernel"

# 6) 接入 Baseband-guard（旧式 LSM：复制源码 + SELinux cred 结构/兼容宏）
bash "$REPO/scripts/integrate_baseband_guard.sh" "$WORKDIR/kernel"

# 7) 配置: cannon_user_defconfig + 配置片段 -> olddefconfig
cd kernel
make O=out ARCH=arm64 cannon_user_defconfig
cat "$FRAGMENT" >> out/.config
make O=out ARCH=arm64 olddefconfig

echo "[setup] 完成: $WORKDIR/kernel (out/.config 已生成)"
echo "[setup] 下一步: bash $REPO/scripts/build.sh $WORKDIR/kernel Image.gz"
