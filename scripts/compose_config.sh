#!/usr/bin/env bash
# 按功能开关组合内核配置片段，输出到 stdout。
#
# 用法:
#   bash scripts/compose_config.sh [选项]
#
# 选项:
#   --bakasu | --no-bakasu
#   --droidspaces=off|mandatory|mandatory+optional|mandatory+optional+backports
#   --nomount | --no-nomount
#   --vintf | --no-vintf
#   --baseband-guard | --no-baseband-guard
#   --all                    等价于全部启用（默认行为）
#
# 默认值与 --all 相同：BakaSU+SUSFS、Droidspaces
# mandatory+optional+backports、NoMount、VINTF、Baseband-guard 全部启用。

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIGS="$REPO/configs"

BAKASU=true
DROIDSPACES="mandatory+optional+backports"
NOMOUNT=true
VINTF=true
BASEBAND_GUARD=true

usage() {
    sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

for arg in "$@"; do
    case "$arg" in
        --bakasu) BAKASU=true ;;
        --no-bakasu) BAKASU=false ;;
        --droidspaces=*) DROIDSPACES="${arg#*=}" ;;
        --nomount) NOMOUNT=true ;;
        --no-nomount) NOMOUNT=false ;;
        --vintf) VINTF=true ;;
        --no-vintf) VINTF=false ;;
        --baseband-guard) BASEBAND_GUARD=true ;;
        --no-baseband-guard) BASEBAND_GUARD=false ;;
        --all)
            BAKASU=true
            DROIDSPACES="mandatory+optional+backports"
            NOMOUNT=true
            VINTF=true
            BASEBAND_GUARD=true
            ;;
        -h|--help) usage; exit 0 ;;
        *) echo "未知选项: $arg" >&2; usage >&2; exit 2 ;;
    esac
done

case "$DROIDSPACES" in
    off|mandatory|mandatory+optional|mandatory+optional+backports) ;;
    *)
        echo "无效的 Droidspaces 级别: $DROIDSPACES" >&2
        usage >&2
        exit 2
        ;;
esac

cat "$CONFIGS/cannon-base.fragment"

if [ "$BAKASU" = true ]; then
    cat "$CONFIGS/cannon-bakasu.fragment"
fi

case "$DROIDSPACES" in
    mandatory)
        cat "$CONFIGS/droidspaces-mandatory.fragment"
        ;;
    mandatory+optional|mandatory+optional+backports)
        cat "$CONFIGS/droidspaces-mandatory.fragment"
        cat "$CONFIGS/droidspaces-optional.fragment"
        ;;
esac

if [ "$NOMOUNT" = true ]; then
    cat "$CONFIGS/cannon-nomount.fragment"
fi

if [ "$VINTF" = true ]; then
    cat "$CONFIGS/cannon-vintf.fragment"
fi

if [ "$BASEBAND_GUARD" = true ]; then
    cat "$CONFIGS/cannon-baseband-guard.fragment"
fi
