#!/usr/bin/env bash
# 将 third_party/nomount 中的 NoMount 内核源码以内置（built-in）方式接入内核树。
#
# 用法: bash scripts/integrate_nomount.sh <内核源码目录>
#
# 幂等：重复执行不会重复追加 fs/Makefile / fs/Kconfig 的接入行。
# 接入后由 configs/cannon-susfs.fragment 中的 CONFIG_NOMOUNT=y 启用。

set -euo pipefail

KDIR="${1:-}"
if [ -z "$KDIR" ] || [ ! -d "$KDIR/fs" ] || [ ! -f "$KDIR/fs/Kconfig" ] || [ ! -f "$KDIR/fs/Makefile" ]; then
    echo "用法: $0 <内核源码目录>" >&2
    exit 2
fi

KDIR="$(cd "$KDIR" && pwd)"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO/third_party/nomount"
DST="$KDIR/fs/nomount"

for f in Kconfig Makefile nomount.c nomount.h; do
    if [ ! -f "$SRC/$f" ]; then
        echo "[nomount] 缺少 $SRC/$f" >&2
        exit 1
    fi
done

mkdir -p "$DST"
cp -f "$SRC/Kconfig" "$SRC/Makefile" "$SRC/nomount.c" "$SRC/nomount.h" "$DST/"

if ! grep -qF 'source "fs/nomount/Kconfig"' "$KDIR/fs/Kconfig"; then
    awk '
        /^endmenu/ { last = NR }
        { lines[NR] = $0 }
        END {
            for (i = 1; i <= NR; i++) {
                if (i == last) print "source \"fs/nomount/Kconfig\""
                print lines[i]
            }
            if (last == 0) print "source \"fs/nomount/Kconfig\""
        }
    ' "$KDIR/fs/Kconfig" > "$KDIR/fs/Kconfig.tmp"
    mv "$KDIR/fs/Kconfig.tmp" "$KDIR/fs/Kconfig"
    echo "[nomount] fs/Kconfig 已接入"
else
    echo "[nomount] fs/Kconfig 已存在，跳过"
fi

if ! grep -q 'CONFIG_NOMOUNT' "$KDIR/fs/Makefile"; then
    printf '\nobj-$(CONFIG_NOMOUNT) += nomount/\n' >> "$KDIR/fs/Makefile"
    echo "[nomount] fs/Makefile 已接入"
else
    echo "[nomount] fs/Makefile 已存在，跳过"
fi

echo "[nomount] 接入完成: $DST"
