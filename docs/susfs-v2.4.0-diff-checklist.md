# SUSFS v2.4.0 4.14 移植差异盘点

对比对象：

- 当前补丁：`patches/cannon-4.14.186-susfs-bakasu.patch`（88 个文件；包含 SUSFS v2.4.0、Droidspaces 非 GKI 配置与补丁、droidspaces-backports 4.14 系列、VINTF 配置隐藏）
- 上游基准：`susfs4ksu`
  - `origin/gki-android14-6.1`，commit `8e40074`
  - `origin/gki-android16-6.12`，commit `14492f4`
  - 两分支均为 SUSFS v2.4.0，`susfs.h` / `susfs_def.h` 内容一致
- 结论：SUSFS v2.4.0 核心逻辑已在，4.14 适配完成；P0 两项缺口已补齐，SELinux 手动钩子不做（BakaSU auto hook）。

## 1. 文件级差异

| 上游文件 | 当前状态 | 说明 |
| --- | --- | --- |
| `mm/memory.c` | ✅ 已补 | `__access_remote_vm()` 的 SUS_MAP 读取阻断 |
| `fs/notify/fdinfo.c` | ✅ 已补 | SUS_KSTAT + SUS_MOUNT inotify fdinfo 分支 |
| `security/selinux/hooks.c` | 不做（可选） | SELinux 隐藏/AVD 伪造体系；4.14 由 BakaSU `selinux_hide_auto.c` 回退 |
| `security/selinux/selinuxfs.c` | 不做（可选） | 同上 |
| `security/selinux/ss/services.c` | 不做（可选） | 同上 |
| `security/selinux/status.c` | 不做（可选） | 同上 |
| `fs/proc/bootconfig.c` | 不适用 | 4.14 没有 `/proc/bootconfig`；在 `fs/proc/cmdline.c` 实现 cmdline 伪造 |
| `fs/exec.c` | 等效 | 上游的 SUSFS 守卫/BakaSU sucompat/preinit 由 BakaSU `ksu_handle_execve_common` 内部处理 |

当前补丁还包含 BakaSU 兼容、工具链修复、Droidspaces 配置与补丁、backports、VINTF 配置隐藏和构建修复。

## 2. 功能开关 × 钩子覆盖

| 功能 | 上游钩子文件 | 当前状态 |
| --- | --- | --- |
| SUS_PATH | `fs/namei.c`、`fs/readdir.c` | ✅ 完整 |
| SUS_MOUNT | `fs/namespace.c`、`fs/proc_namespace.c`、`fs/proc/fd.c`、`fs/statfs.c`、`fs/super.c`、`fs/notify/fdinfo.c` | ✅ 完整 |
| SUS_KSTAT | `fs/stat.c`、`fs/proc/fd.c`、`fs/notify/fdinfo.c`、`fs/proc/task_mmu.c`、`fs/statfs.c` | ✅ 完整 |
| SUS_MAP | `fs/proc/task_mmu.c`、`fs/proc/base.c`、`mm/memory.c` | ✅ 完整 |
| OPEN_REDIRECT | `fs/namei.c`、`fs/proc/base.c`、`fs/proc/task_mmu.c` | ✅ 完整 |
| SPOOF_UNAME | `kernel/sys.c`、`kernel/utsname_sysctl.c`、`fs/proc/version.c` | ✅ 完整 |
| SPOOF_CMDLINE_OR_BOOTCONFIG | `fs/proc/cmdline.c`（4.14 无 bootconfig） | ✅ 完整 |
| PRIORITY_UID_FILTER | `block/ioprio.c`、`kernel/sys.c` | ✅ 完整 |
| HIDE_KSU_SUSFS_SYMBOLS | `scripts/kallsyms.c`、`scripts/link-vmlinux.sh` | ✅ 完整（610 个符号；已剔除 8 个重名通用 static） |
| ENABLE_LOG | `fs/susfs.c` | ✅ 已开启 |

## 3. 4.14 适配差异

| 位置 | 4.14 适配方式 |
| --- | --- |
| `fs/proc/task_mmu.c` | 无 `vma_lookup` / `mmap_read_lock_killable` / `mas_find`；用 `find_vma` + `down_read`；`smaps_rollup` 用跳过 VMA 的方式；OPEN_REDIRECT 的 end 用 `vma->vm_end`（4.14 无 `VMA_PAD_START`） |
| `fs/notify/fdinfo.c` | 用 `mark->connector->inode`（5.x 是 `fsnotify_conn_inode`） |
| `fs/namespace.c` | `ida_pre_get` / `ida_get_new_above` 旧 API；`init_fs_pin` 代替 `INIT_HLIST_HEAD` |
| `fs/super.c` | unnamed dev 的 `ida_pre_get` / `ida_get_new_above` 旧 API |
| `fs/stat.c` | 用局部 `sus_result_mask`，不把 `STATX_SUS_KSTAT` 写入 `result_mask` |
| `fs/open.c` | 4.14 原本无 `faccessat2`；backports 后由 `do_faccessat()` 统一处理 |
| `fs/exec.c` | 直接调用 BakaSU `ksu_handle_execveat`，其内部已检查 `no_su` 并处理 sucompat/preinit |

## 4. checklist

- [x] P0 `fs/notify/fdinfo.c`：SUS_MOUNT inotify fdinfo 分支
- [x] P0 `mm/memory.c`：`__access_remote_vm()` SUS_MAP 阻断
- [x] P1 `task_mmu.c` 真机回归（用户确认功能正常）
- [x] P1 SUS_MOUNT 回归（用户确认功能正常）
- [x] P2（不做）SELinux 手动钩子：BakaSU 4.14 默认走 `selinux_hide_auto.c`
- [x] P2 隐藏符号表：通过 `symbol-collision-report` 对比 vmlinux 与 BakaSU/SUSFS 对象，已剔除 8 个会误隐藏内核其他对象的通用 static 名称；保留 `ksu_`/`susfs_` 等有效隐藏项
- [x] P3 文档与发布收尾（README、release-v12、AnyKernel3 工作流已更新）

## 5. 配置与构建决策

- `CONFIG_KSU_SUSFS_ENABLE_LOG=y`：开启内核 SUSFS 日志支持；运行时可用 `ksu_susfs enable_log 0|1` 开关
- SELinux 手动钩子不做，保留 BakaSU auto hook
- VINTF：在 `kernel/Makefile` 的 `config_data.gz` 生成阶段把 `CONFIG_SYSVIPC`、`CONFIG_IP6_NF_NAT` 隐藏为 `n`，实际内核配置不变
- Droidspaces：非 GKI 必选 + 可选配置；`kernel/cgroup/cgroup.c` 增加 `frozen 0`
- AnyKernel3：工作流自动克隆、打包并上传 `cannon-bakasu-AnyKernel3.zip`；上传使用 `archive: false`

## 6. 6.1 / 6.12 差异说明

`gki-android16-6.12` 比 6.1 多两个符号：`susfs_get_non_sus_mnt_id_unique_from_mnt`、`susfs_selinux_lsm_setattr`。它们不在 6.1 基准里，属于较新的增量，本次 4.14 v2.4.0 对齐不要求。
