#!/usr/bin/env bash
# 将 third_party/baseband-guard 中的 Baseband-guard 源码接入内核树。
#
# 用法: bash scripts/integrate_baseband_guard.sh <内核源码目录>
#
# 目标内核为 4.14（旧式 LSM，无 DEFINE_LSM / CONFIG_LSM），按上游 setup.sh 的
# pre-5.1 路径接入：把 bbg_cred 嵌入 SELinux 的 task_security_struct，并在
# security/selinux/Makefile 中追加兼容宏。配置由
# configs/cannon-baseband-guard.fragment 中的 CONFIG_BBG=y 启用。
#
# 源码 vendored from https://github.com/vc-teahouse/Baseband-guard
# commit 48d9fdea643bcb41d204541400e9d8656b97a54f

set -euo pipefail

KDIR="${1:-}"
if [ -z "$KDIR" ] || [ ! -d "$KDIR/security" ] || [ ! -d "$KDIR/include" ]; then
    echo "用法: $0 <内核源码目录>" >&2
    exit 2
fi

KDIR="$(cd "$KDIR" && pwd)"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/third_party/baseband-guard"
DST="$KDIR/Baseband-guard"

for f in Kconfig Makefile baseband_guard.c baseband_guard.h kernel_compat.h \
         blkdev_helper.c blkdev_helper.h sepatch.txt tracing/tracing.c \
         tracing/tracing.h tracing/kernel_compat.h tracing/Makefile; do
    if [ ! -f "$SRC/$f" ]; then
        echo "[bbg] 缺少 $SRC/$f" >&2
        exit 1
    fi
done

# 1) 复制源码到内核树根部，并按上游约定建立 security/baseband-guard 软链
rm -rf "$DST"
mkdir -p "$DST"
cp -a "$SRC/." "$DST/"

ln -sfn ../Baseband-guard "$KDIR/security/baseband-guard"

# 2) security/Makefile 接入
if ! grep -qF 'obj-$(CONFIG_BBG) += baseband-guard/' "$KDIR/security/Makefile"; then
    printf '\nobj-$(CONFIG_BBG) += baseband-guard/\n' >> "$KDIR/security/Makefile"
    echo "[bbg] security/Makefile 已接入"
else
    echo "[bbg] security/Makefile 已存在，跳过"
fi

# 3) security/Kconfig 接入（插在最后一个 endmenu 之前）
if ! grep -qF 'source "security/baseband-guard/Kconfig"' "$KDIR/security/Kconfig"; then
    awk '
        /^endmenu/ { last = NR }
        { lines[NR] = $0 }
        END {
            for (i = 1; i <= NR; i++) {
                if (i == last) print "source \"security/baseband-guard/Kconfig\""
                print lines[i]
            }
            if (last == 0) print "source \"security/baseband-guard/Kconfig\""
        }
    ' "$KDIR/security/Kconfig" > "$KDIR/security/Kconfig.tmp"
    mv "$KDIR/security/Kconfig.tmp" "$KDIR/security/Kconfig"
    echo "[bbg] security/Kconfig 已接入"
else
    echo "[bbg] security/Kconfig 已存在，跳过"
fi

# 4) LSM 接入：4.14 是旧式 LSM（无 DEFINE_LSM），需要修改 SELinux 的
#    task_security_struct 并引入 bbg_tracing.h。
if grep -q '#define DEFINE_LSM(lsm)' "$KDIR/include/linux/lsm_hooks.h"; then
    echo "[bbg] 检测到 DEFINE_LSM：这是现代 LSM，需自行把 baseband_guard 加入 CONFIG_LSM" >&2
    exit 1
fi

OBJSEC="$KDIR/security/selinux/include/objsec.h"
if [ ! -f "$OBJSEC" ]; then
    echo "[bbg] 找不到 $OBJSEC，内核未启用 SELinux？" >&2
    exit 1
fi

if ! grep -q 'bbg_tracing.h' "$OBJSEC"; then
    sed -i '/#include "avc.h"/a #include "bbg_tracing.h"' "$OBJSEC"
fi

if ! grep -q 'bbg_cred' "$OBJSEC"; then
    sed -i '/^[[:space:]]*u32[[:space:]]\+sockcreate_sid[[:space:]]*;/a\	struct bbg_cred_security_struct bbg_cred; /* bbg cred security */' "$OBJSEC"
fi

ln -sfn ../../../Baseband-guard/tracing/tracing.h \
    "$KDIR/security/selinux/include/bbg_tracing.h"

if ! grep -q 'BBG_USE_DEFINE_LSM' "$KDIR/security/selinux/Makefile"; then
    cat "$DST/sepatch.txt" >> "$KDIR/security/selinux/Makefile"
    echo "[bbg] security/selinux/Makefile 已追加兼容宏"
else
    echo "[bbg] security/selinux/Makefile 已存在兼容宏，跳过"
fi

echo "[bbg] 接入完成: $DST（启用配置: CONFIG_BBG=y）"
