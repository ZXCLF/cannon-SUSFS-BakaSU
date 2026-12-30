#!/usr/bin/env python3
"""Report which BakaSU/SUSFS static symbol-hide entries collide with the kernel.

The hide list in scripts/kallsyms.c is matched by name only.  A name that is
also defined by an unrelated kernel object therefore removes that symbol from
/proc/kallsyms too.  This script compares the final vmlinux symbol table with
the BakaSU/SUSFS objects and reports the collisions.
"""

import os
import re
import subprocess
import sys
from collections import Counter

NM = "llvm-nm"

# Names with these prefixes are BakaSU/SUSFS-owned by convention.  Some of
# them live in modified files other than kernelsu.o/fs/susfs.o, so a vmlinux
# count larger than the two-object count is not automatically a collision.
UNIQUE_PREFIXES = (
    "ksu_",
    "susfs_",
    "__ksu_",
    "__susfs_",
    "kernelsu_",
    "__initcall_kernelsu",
    "__exitcall_kernelsu",
    "__ksymtab_",
    "__kstrtab_",
    "__kcrctab_",
    "__param_",
    "KERNEL_SU_",
    "LH_SUS_",
    "OPEN_REDIRECT_",
    "SUS_",
)


def parse_hide_list(kallsyms_c: str) -> list[str]:
    src = open(kallsyms_c, encoding="utf-8").read()
    match = re.search(
        r"static const char \* const ksu_susfs_prefixes\[\]\s*=\s*\{(.*?)\n\t\};",
        src,
        re.S,
    )
    if not match:
        raise SystemExit(f"cannot find ksu_susfs_prefixes[] in {kallsyms_c}")
    return re.findall(r'"([^"]+)"', match.group(1))


def symbol_counts(path: str) -> Counter:
    if not os.path.isfile(path):
        print(f"warning: missing {path}", file=sys.stderr)
        return Counter()

    out = subprocess.check_output(
        [NM, "--defined-only", path],
        text=True,
        stderr=subprocess.DEVNULL,
    )
    counts = Counter()
    for line in out.splitlines():
        fields = line.split()
        if len(fields) < 3:
            continue
        typ, name = fields[-2], fields[-1]
        if typ in ("U", "u") or name.startswith("$"):
            continue
        counts[name] += 1
    return counts


def has_unique_prefix(name: str) -> bool:
    return name.startswith(UNIQUE_PREFIXES)


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit("usage: report_symbol_collisions.py <kernel-dir> [report]")

    kdir = sys.argv[1]
    outdir = os.path.join(kdir, "out")
    report_path = sys.argv[2] if len(sys.argv) > 2 else "symbol_collision_report.txt"

    hidden = parse_hide_list(os.path.join(kdir, "scripts", "kallsyms.c"))
    hidden_set = set(hidden)
    vmlinux = symbol_counts(os.path.join(outdir, "vmlinux"))
    baka = symbol_counts(os.path.join(outdir, "drivers", "kernelsu", "kernelsu.o"))
    susfs = symbol_counts(os.path.join(outdir, "fs", "susfs.o"))
    owned = baka + susfs

    generic_collisions = []
    prefixed_collisions = []
    absent_vmlinux = []
    absent_objects = []

    for name in sorted(hidden_set):
        v_count = vmlinux[name]
        o_count = owned[name]
        extra = v_count - o_count
        if o_count == 0:
            absent_objects.append((name, v_count))
        if v_count == 0:
            absent_vmlinux.append(name)
        if extra > 0:
            row = (name, v_count, o_count, extra)
            if has_unique_prefix(name):
                prefixed_collisions.append(row)
            else:
                generic_collisions.append(row)

    def by_extra(rows):
        return sorted(rows, key=lambda r: (-r[3], r[0]))

    lines = [
        "# BakaSU/SUSFS symbol-hide collision report",
        f"# hidden entries: {len(hidden_set)}",
        f"# vmlinux defined symbols: {sum(vmlinux.values())} (unique {len(vmlinux)})",
        f"# BakaSU/SUSFS object symbols: {sum(owned.values())} (unique {len(owned)})",
        f"# generic collisions: {len(generic_collisions)}",
        f"# prefixed collisions: {len(prefixed_collisions)}",
        f"# hidden names absent from vmlinux: {len(absent_vmlinux)}",
        f"# hidden names absent from the two objects: {len(absent_objects)}",
        "",
        "# name\tvmlinux\tobjects\textra",
    ]

    lines.append("# generic collisions (not classified as ksu/susfs-prefixed):")
    for name, v_count, o_count, extra in by_extra(generic_collisions):
        lines.append(f"{name}\t{v_count}\t{o_count}\t{extra}")

    lines.append("")
    lines.append("# prefixed collisions (may be owned by other patched files):")
    for name, v_count, o_count, extra in by_extra(prefixed_collisions):
        lines.append(f"{name}\t{v_count}\t{o_count}\t{extra}")

    lines.append("")
    lines.append("# hidden names absent from the two objects (may live in other patched files):")
    for name, v_count in sorted(absent_objects):
        lines.append(f"{name}\t{v_count}")

    lines.append("")
    lines.append("# hidden names absent from vmlinux:")
    lines.extend(sorted(absent_vmlinux))
    lines.append("")

    with open(report_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"hidden={len(hidden_set)} generic_collisions={len(generic_collisions)} "
          f"prefixed_collisions={len(prefixed_collisions)} "
          f"absent_vmlinux={len(absent_vmlinux)} absent_objects={len(absent_objects)}")
    print(f"report: {report_path}")
    for row in by_extra(generic_collisions)[:20]:
        print("GENERIC", *row, sep="\t")


if __name__ == "__main__":
    main()
