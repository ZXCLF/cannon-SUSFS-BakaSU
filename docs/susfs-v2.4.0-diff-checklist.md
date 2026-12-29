# SUSFS v2.4.0 4.14 移植差异盘点

对比对象：

- 当前补丁：`patches/cannon-4.14.186-susfs-bakasu.patch`（commit `721e173`，51 个文件）
- 上游基准：`susfs4ksu`
  - `origin/gki-android14-6.1`，commit `8e40074`
  - `origin/gki-android16-6.12`，commit `14492f4`
  - 两分支均为 SUSFS v2.4.0，`susfs.h` / `susfs_def.h` 内容一致
- 结论：SUSFS v2.4.0 核心逻辑已在，差异主要是 4.14 适配；**真正缺失的功能钩子只有 2 处**。

## 1. 文件级差异

| 上游文件 | 当前状态 | 说明 |
| --- | --- | --- |
| `mm/memory.c` | **缺失** | `__access_remote_vm()` 的 SUS_MAP 读取阻断（防止 `/proc/pid/mem`、ptrace 读被 sus_map 隐藏的页） |
| `fs/notify/fdinfo.c` | **部分缺失** | 只有 SUS_KSTAT 分支，缺 SUS_MOUNT 的 inotify fdinfo 分支；4.14 需要把 `struct file *` 传入 `show_fdinfo` |
| `security/selinux/hooks.c` | 缺失（可选） | SELinux 隐藏/AVD 伪造体系 |
| `security/selinux/selinuxfs.c` | 缺失（可选） | `/sys/fs/selinux/status`、`context`、`access` 伪造 |
| `security/selinux/ss/services.c` | 缺失（可选） | policy 提交与 bool 变更时保留 seqno |
| `security/selinux/status.c` | 缺失（可选） | status page 更新绕过 |
| `fs/proc/bootconfig.c` | 不适用 | 4.14 没有 `/proc/bootconfig`；当前在 `fs/proc/cmdline.c` 实现 cmdline 伪造 |
| `fs/exec.c` | 等效 | 上游的 SUSFS 守卫/BakaSU sucompat/preinit 由 BakaSU `ksu_handle_execve_common` 内部处理，无需重复接 |

当前补丁多出来的文件主要是 BakaSU 兼容、工具链修复和构建修复（`arch/arm64/*`、MTK battery/vcu、`fts8719/fw_sample.i`、`Makefile` 等），不属于 SUSFS 功能。

## 2. 功能开关 × 钩子覆盖

| 功能 | 上游钩子文件 | 当前状态 |
| --- | --- | --- |
| SUS_PATH | `fs/namei.c`、`fs/readdir.c` | ✅ 完整 |
| SUS_MOUNT | `fs/namespace.c`、`fs/proc_namespace.c`、`fs/proc/fd.c`、`fs/statfs.c`、`fs/super.c`、`fs/notify/fdinfo.c` | ⚠️ 仅缺 fdinfo inotify 分支 |
| SUS_KSTAT | `fs/stat.c`、`fs/proc/fd.c`、`fs/notify/fdinfo.c`、`fs/proc/task_mmu.c`、`fs/statfs.c` | ✅ 完整 |
| SUS_MAP | `fs/proc/task_mmu.c`、`fs/proc/base.c`、`mm/memory.c` | ⚠️ 缺 `mm/memory.c` |
| OPEN_REDIRECT | `fs/namei.c`、`fs/proc/base.c`、`fs/proc/task_mmu.c` | ✅ 完整 |
| SPOOF_UNAME | `kernel/sys.c`、`kernel/utsname_sysctl.c`、`fs/proc/version.c` | ✅ 完整 |
| SPOOF_CMDLINE_OR_BOOTCONFIG | `fs/proc/cmdline.c`（4.14 无 bootconfig） | ✅ 完整 |
| PRIORITY_UID_FILTER | `block/ioprio.c`、`kernel/sys.c` | ✅ 完整 |
| HIDE_KSU_SUSFS_SYMBOLS | `scripts/kallsyms.c`、`scripts/link-vmlinux.sh` | ✅ 完整（605 个符号） |
| ENABLE_LOG | `fs/susfs.c` | ✅ 完整（已开启） |

## 3. 4.14 适配差异（非缺失，但需回归验证）

| 位置 | 4.14 适配方式 |
| --- | --- |
| `fs/proc/task_mmu.c` | 无 `vma_lookup` / `mmap_read_lock_killable` / `mas_find`；用 `find_vma` + `down_read`；`smaps_rollup` 用跳过 VMA 的方式；OPEN_REDIRECT 的 end 用 `vma->vm_end`（4.14 无 `VMA_PAD_START`） |
| `fs/notify/fdinfo.c` | 用 `mark->connector->inode`（5.x 是 `fsnotify_conn_inode`） |
| `fs/namespace.c` | `ida_pre_get` / `ida_get_new_above` 旧 API；`init_fs_pin` 代替 `INIT_HLIST_HEAD` |
| `fs/super.c` | unnamed dev 的 `ida_pre_get` / `ida_get_new_above` 旧 API |
| `fs/stat.c` | 用局部 `sus_result_mask`，不把 `STATX_SUS_KSTAT` 写入 `result_mask`，不会泄露给用户态 |
| `fs/open.c` | 4.14 无 `faccessat2`，只 hook `faccessat` |
| `fs/exec.c` | 直接调用 BakaSU `ksu_handle_execveat`，其内部已检查 `no_su` 并处理 sucompat/preinit |

## 4. 后续 checklist

- [x] **P0** `fs/notify/fdinfo.c`：补 SUS_MOUNT 的 inotify fdinfo 分支（改 `show_fdinfo` 签名传入 `struct file *`，用 `mark->connector` 适配 4.14），回归 `/proc/self/fdinfo/*`
- [x] **P0** `mm/memory.c`：在 `__access_remote_vm()` 加 `SUSFS_IS_INODE_SUS_MAP` 读取阻断，回归 `/proc/pid/mem`、ptrace。注意 4.14 的 `vma` 是 `get_user_pages_remote()` 的输出参数、循环开始时未初始化，需先 `vma = find_vma(mm, addr)` 再判断
- [x] **P1** `task_mmu.c` 真机回归：`maps`、`smaps`、`smaps_rollup`、`map_files`、`pagemap`（用户确认功能正常）
- [x] **P1** SUS_MOUNT 回归：`/proc/self/mountinfo`、`mounts`、`vfsstat`、`statfs`、`/proc/pid/fdinfo`（用户确认功能正常）
- [x] **P2（不做）** SELinux 手动钩子：BakaSU 在 4.14 默认走 `selinux_hide_auto.c`，且源码注明 4.14- 不能用上游手动钩子；当前未定义 `KSU_COMPAT_HAS_SUSFS_FEATURE_SELINUX_HIDE`，维持 auto 回退
- [ ] **P2** 隐藏符号表：当前 613 个名称包含 BakaSU 目标文件里的通用 static 符号，后续可过滤为仅 `ksu_`/`susfs_` 前缀，避免误隐藏内核同名符号
- [ ] **P3** 文档与发布收尾（README、CI pack boot、Release）

## 6. 配置决策

- `CONFIG_KSU_SUSFS_ENABLE_LOG=y`：开启内核 SUSFS 日志支持；编译后默认开启，可用 `ksu_susfs enable_log 0` 在运行时关闭。
- SELinux 手动钩子不做，保留 BakaSU auto hook。

## 5. 6.1 / 6.12 差异说明

`gki-android16-6.12` 比 6.1 多两个符号：`susfs_get_non_sus_mnt_id_unique_from_mnt`、`susfs_selinux_lsm_setattr`。它们不在 6.1 基准里，属于较新的增量，本次 4.14 v2.4.0 对齐不要求。
