# 4.x 非 GKI 内核移植指南

以 Redmi Note 9 5G（cannon，Linux 4.14.186，小米 `cannon-r-oss`）为例，记录把
**BakaSU + SUSFS v2.4.0 + Droidspaces 内核支持 + VINTF 配置隐藏 + AnyKernel3 工作流**
接入一个 4.x 非 GKI Android 内核的过程、难点与解决方案，供其他 4.x 机型参考。

> 注意：本仓库的 `patches/cannon-4.14.186-susfs-bakasu.patch` 是 cannon 专用补丁，
> 里面还包含 MTK 电池/VCU、FocalTech 固件、arm64 汇编和工具链修复等设备相关内容。
> 移植到其他机型时不要整包照搬，应按下面章节逐项取用。

## 1. 目标与组件

| 组件 | 作用 | 参考来源 |
| --- | --- | --- |
| BakaSU | 内核侧 root / sucompat / preinit / SELinux hide | `Baka-SU/BakaSU`（pin 到 dev `745447ad`） |
| SUSFS v2.4.0 | 路径、挂载、stat、map、uname、cmdline 等隐藏 | `simonpunk/susfs4ksu` 的 GKI 6.1/6.12 分支 |
| Droidspaces 配置 | 命名空间、IPC、cgroup、netfilter 等 | `Droidspaces-OSS/Documentation/Kernel-Configuration.md` |
| droidspaces-backports | 让 4.14 跑 systemd 258+、非特权容器网络 | `Droidspaces/droidspaces-backports` 的 4.14 系列 |
| VINTF 配置隐藏 | 让内核配置通过 Android 兼容性矩阵检查 | 本仓库 `kernel/Makefile` 改动 |
| AnyKernel3 | 不依赖原厂 boot.img 的刷机包 | `osm0sis/AnyKernel3` |

## 2. 工具链与基础准备

- 环境：Ubuntu 22.04，clang-13 / lld-13 / llvm-13，`aarch64-linux-gnu-` binutils。
- 老内核常见问题：内核 Makefile 的 `-no-integrated-as` 会让 BakaSU 的 preinit runner
  调用宿主 `as`，报 `/usr/bin/as: unrecognized option '-EL'`。把 `CLANG_FLAGS` 改为
  `-integrated-as`，并让内核与 BakaSU runner 统一使用 clang 集成汇编器。
- 原厂源码缺文件：例如 FocalTech 触摸驱动需要
  `drivers/input/touchscreen/fts8719/include/firmware/fw_sample.i`，缺了会编译失败；
  从对应厂商/LineageOS 仓库取真实文件放到驱动目录，不要用空占位。
- 保留原厂内核版本串（`init/version.c`、`kernel/utsname_sysctl.c`、`fs/proc/version.c`
  的改动），避免影响 VINTF、模块或用户态判断。

## 3. 接入 BakaSU

1. 克隆 BakaSU，checkout 到 dev 提交（本仓库为 `745447ad`，包含 SELinux hide 的
   锁、解析一次、回调回滚修复）。
2. 把 `BakaSU/kernel` 软链到内核树的 `drivers/kernelsu`。
3. BakaSU 的 `tools/inline_hook_check.mk` 会检查这些内核钩子是否存在：
   - `kernel/sys.c`：`ksu_handle_setresuid`
   - `fs/exec.c`：`ksu_handle_execveat`
   - `fs/open.c`：`ksu_handle_faccessat`
   - `fs/read_write.c`：`ksu_handle_sys_read`
   - `fs/stat.c`：`ksu_handle_stat`、`ksu_handle_vfs_fstat`
   - `kernel/reboot.c`：`ksu_handle_sys_reboot`
   - `drivers/input/input.c`：`ksu_handle_input_handle_event`
   - 同时会拒绝旧钩子名（`ksu_vfs_read_hook`、`ksu_input_hook`、`ksu_execveat_hook`、
     `ksu_init_rc_hook`）。
4. sucompat 和 preinit 由 BakaSU 的 `ksu_handle_execve_common` 内部处理，
   `fs/exec.c` 直接调用 `ksu_handle_execveat` 即可。
5. **SELinux**：4.14 使用 BakaSU 的 `selinux_hide_auto.c`（运行时打补丁）。
   不要往 `security/selinux/hooks.c` 添加 `ksu_selinux_hide_running`，否则 BakaSU 会
   切到手动钩子路径；BakaSU 源码明确注明 4.14- 不能用上游手动钩子。
6. 配置：`CONFIG_KSU=y`、`CONFIG_KSU_SUSFS=y`；其余 `CONFIG_KSU_SUSFS_*` 见下一节。

## 4. 移植 SUSFS v2.4.0

参考上游 `susfs4ksu` 的 `gki-android14-6.1` / `gki-android16-6.12` 分支：

- 取 `kernel_patches/fs/susfs.c`、`include/linux/susfs.h`、`susfs_def.h`
- 参考 `50_add_susfs_in_gki-*.patch` 的钩子位置
- 用 `scripts/kallsyms.c` + `scripts/link-vmlinux.sh` 的改动做隐藏符号

主要钩子文件：

| 功能 | 文件 |
| --- | --- |
| SUS_PATH | `fs/namei.c`、`fs/readdir.c` |
| SUS_MOUNT | `fs/namespace.c`、`fs/proc_namespace.c`、`fs/proc/fd.c`、`fs/statfs.c`、`fs/super.c`、`fs/notify/fdinfo.c` |
| SUS_KSTAT | `fs/stat.c`、`fs/proc/fd.c`、`fs/notify/fdinfo.c`、`fs/proc/task_mmu.c`、`fs/statfs.c` |
| SUS_MAP | `fs/proc/task_mmu.c`、`fs/proc/base.c`、`mm/memory.c` |
| OPEN_REDIRECT | `fs/namei.c`、`fs/proc/base.c`、`fs/proc/task_mmu.c` |
| SPOOF_UNAME | `kernel/sys.c`、`kernel/utsname_sysctl.c`、`fs/proc/version.c` |
| SPOOF_CMDLINE | `fs/proc/cmdline.c`（4.14 无 bootconfig） |
| PRIORITY_UID_FILTER | `block/ioprio.c`、`kernel/sys.c` |

### 4.14 适配要点

- `fs/proc/task_mmu.c`：没有 `vma_lookup` / `mmap_read_lock_killable` / `mas_find`，
  用 `find_vma` + `down_read`；`smaps_rollup` 采用跳过 VMA 的写法；OPEN_REDIRECT
  的 end 用 `vma->vm_end`（4.14 无 `VMA_PAD_START`）。
- `fs/notify/fdinfo.c`：用 `mark->connector->inode`，不是 `fsnotify_conn_inode`；
  SUS_MOUNT 分支需要把 `struct file *` 传进 `inotify_fdinfo`；注意 `orig_flow:` 标签后
  不能直接跟变量声明，加一个空语句 `;`。
- `fs/namespace.c` / `fs/super.c`：IDA 旧 API，用 `ida_pre_get` + `ida_get_new_above`。
- `fs/stat.c`：用局部 `sus_result_mask`，不要直接把 `STATX_SUS_KSTAT` 写进
  `stat->result_mask`，否则会泄露给用户态。
- `fs/open.c`：4.14 原本没有 `faccessat2`；应用 Droidspaces backports 后由
  `do_faccessat()` 统一处理。
- `mm/memory.c`：`__access_remote_vm()` 里先 `vma = find_vma(mm, addr)`，再判断
  `SUSFS_IS_INODE_SUS_MAP`；4.14 的 `vma` 在循环开始时未初始化，不能直接抄 6.1。
- `fs/exec.c`：直接调用 BakaSU `ksu_handle_execveat`，其内部已做 `no_su` 检查。
- `security/selinux/avc.c`：保留 AVD 日志伪造；SELinux 手动钩子不做。

### 隐藏符号

- `scripts/kallsyms.c` 中加入 `ksu_susfs_prefixes[]` 数组，配合
  `scripts/link-vmlinux.sh` 在链接阶段过滤。
- 符号要**同时**从 `kernelsu.o`、`fs/susfs.o` 和最终 `vmlinux` 提取：
  只扫 `susfs.o` 会漏掉定义在 `fs/namespace.c` / `fs/proc_namespace.c` 的
  `susfs_show_*` 等函数。
- 过滤 weak 符号（如 `path_mount`、`path_umount`、`__flush_icache_range` 等），
  避免误隐藏内核自身符号。
- 启用 `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y`。当前列表 610 个符号。
  BakaSU 目标文件里的通用 static 符号（如 `count`、`g` 等）会与内核其他对象
  重名；CI 用 `scripts/report_symbol_collisions.py` 对比最终 `vmlinux` 与
  `kernelsu.o`/`susfs.o`，已剔除 8 个确实碰撞的名称。以后更新 BakaSU 时，
  先看 `symbol-collision-report` artifact，再决定是否增删列表。
- `CONFIG_KSU_SUSFS_ENABLE_LOG=y` 开启日志支持；运行时用
  `ksu_susfs enable_log 0|1` 开关。

## 5. Droidspaces 内核支持

### 5.1 必选配置

```text
CONFIG_SYSVIPC=y
CONFIG_POSIX_MQUEUE=y
CONFIG_IPC_NS=y
CONFIG_CGROUP_DEVICE=y
CONFIG_CGROUP_NET_PRIO=y
CONFIG_DEVTMPFS=y
CONFIG_NF_TABLES=y
CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y
CONFIG_BRIDGE_NETFILTER=y
```

其余必选（`SYSCTL`、`NAMESPACES`、`PID_NS`、`UTS_NS`、`SECCOMP`、`SECCOMP_FILTER`、
`CGROUPS`、`CGROUP_SCHED`、`FAIR_GROUP_SCHED`、`CGROUP_FREEZER`、`OVERLAY_FS`、
`NET_NS`、`VETH`、`BRIDGE`、`NETFILTER`、`NF_CONNTRACK`、`IP_NF_IPTABLES` 等）
在多数 Android 内核里已经开启，逐项核对即可。

### 5.2 可选配置

```text
CONFIG_CFS_BANDWIDTH=y
CONFIG_CGROUP_PIDS=y
CONFIG_IP6_NF_NAT=y
CONFIG_NF_NAT_IPV6=y
CONFIG_IP6_NF_TARGET_MASQUERADE=y
CONFIG_MACVLAN=y
CONFIG_USER_NS=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_TMPFS_XATTR=y
CONFIG_NETFILTER_XT_TARGET_LOG=y
CONFIG_NETFILTER_XT_MATCH_RECENT=y
CONFIG_IP_SET=y
CONFIG_IP_SET_HASH_IP=y
CONFIG_IP_SET_HASH_NET=y
CONFIG_NETFILTER_XT_SET=y
```

4.14 里不存在的选项不用管：`CONFIG_FW_LOADER_COMPRESS`、
`CONFIG_NF_CONNTRACK_NETLINK`、`CONFIG_NETFILTER_XT_TARGET_MASQUERADE`、
`CONFIG_ANDROID_PARANOID_NETWORK`、`CONFIG_IP_NF_TARGET_ULOG`。

### 5.3 补丁

- `Documentation/resources/kernel-patches/non-GKI/` 下：
  - `01.fix_kernel_panic_in_xt_qtaguid.patch`：内核没有 `net/netfilter/xt_qtaguid.c`
    时跳过
  - `02.fix_restore cgroup file prefix handling .patch`：合并进内核补丁
- `droidspaces-backports`：
  - 先跑 `tools/probe-kernel.sh <内核树>`；本机 `pidfd_open yes`，所以跳过
    `pidfd-backport-4.14/`
  - 应用 `kernel-4.14-series/` 的 11 个补丁（`git am` 或 `patch -p1`）
  - `cgroup_events_frozen no` 时，把 4.9 系列第 15 个补丁的 7 行加到
    `kernel/cgroup/cgroup.c` 的 `cgroup_events_show()`，输出 `frozen 0`，
    避免 systemd 256+ 的 login session / scope stop 挂起
  - 补丁 4–9 主要服务 systemd 260+；只跑 systemd 258/259 时可以少打一些

本仓库/工作流中拆分为：

- `patches/cannon-4.14.186-droidspaces.patch`：必选的 cgroup prefix 修复，
  任何非 `off` 的 Droidspaces 级别都会应用
- `patches/cannon-4.14.186-droidspaces-backports.patch`：11 个 backports 补丁
  + cgroup `frozen 0` 修复，仅 `mandatory+optional+backports` 级别应用

### 5.4 兼容性注意

- `CONFIG_MODVERSIONS=y` 下，补丁 0004 给 `struct kstat` 加 `mnt_id` 会改变
  `vfs_getattr`、`vfs_getattr_nosec`、`generic_fillattr`、`vfs_statx`、
  `vfs_statx_fd` 的 CRC。引用了这些符号的原厂 vendor 模块会加载失败；
  本设备实测 WiFi/蓝牙/相机/TEE 正常（这些模块未引用上述符号）。换机型要实测。
- 4.14 的 cgroup v2 没有 CPU controller / freezer，CPU 限制需要走 cgroup v1。
- 验证：`droidspaces check` 或 App 的 Settings → Requirements → Check Requirements。

## 6. VINTF 配置隐藏

Android 启动时，VINTF 会用 `/system/etc/vintf/compatibility_matrix.*.xml` 检查内核配置。
如果某项要求为 `n` 而实际为 `y`，会提示“您的设备内部出现了问题”。

### 6.1 找冲突项

1. 取目标 ROM 的 `compatibility_matrix.*.xml`（framework 的 level 对应 Android 版本）。
2. 只看 `<kernel version="4.14.x">` 条目（VINTF 按主次版本匹配，4.14.186 匹配
   `4.14.180`）。
3. 注意条目里的 `<conditions>`：只有条件满足时才生效。
4. 对比本机 `.config`，找出要求 `n` 而实际为 `y` 的项。

本仓库使用的 Android 11（level 5）矩阵里，4.14 条目要求：

- `CONFIG_SYSVIPC=n`（level 3/4/5 都要求）
- `CONFIG_IP6_NF_NAT=n`（level 5）

其他 4.14 条目没有配置冲突；level 1/2/legacy 只有 3.18/4.4/4.9，没有 4.14 条目。

### 6.2 隐藏方法

修改 `kernel/Makefile` 中 `config_data.gz` 的生成：在 gzip 之前把冲突项改成 `n`。
4.14 没有 6.1 教程里的 `$(obj)/config_data` 中间文件，需要改 `if_changed,gzip`：

```makefile
quiet_cmd_ikconfiggz = GZIP    $@
cmd_ikconfiggz = sed -e 's/^CONFIG_IP6_NF_NAT=y$$/CONFIG_IP6_NF_NAT=n/' \
                     -e 's/^CONFIG_SYSVIPC=y$$/CONFIG_SYSVIPC=n/' \
                     $(filter-out FORCE,$^) | gzip -n -f -9 > $@
$(obj)/config_data.gz: $(KCONFIG_CONFIG) FORCE
	$(call if_changed,ikconfiggz)
```

这只影响 `/proc/config.gz` 的显示，实际内核功能不变。必须保留
`CONFIG_IKCONFIG=y` / `CONFIG_IKCONFIG_PROC=y`。验证方法：从 `Image.gz` 中找
`IKCFG_ST` / `IKCFG_ED`，解压后检查配置。

换其他 ROM 时，重新看它的兼容性矩阵；如果某个版本要求某配置为 `y` 而实际没有，
隐藏解决不了，需要真正开启。

## 7. AnyKernel3 与 CI

- 工作流克隆 AnyKernel3 到固定 commit，拷贝 `configs/anykernel.sh` 和
  `Image.gz`，打包并上传。
- `configs/anykernel.sh` 关键项：
  - `device.name1=cannon`（换成目标机型代号）
  - `BLOCK=auto`（自动检测 boot 分区）
  - `IS_SLOT_DEVICE=0`（非 A/B）
  - `do.modules=0`、`do.systemless=0`
  - `PATCH_VBMETA_FLAG=auto`
- 上传 AnyKernel3 zip 时用 `actions/upload-artifact@v7` + `archive: false`，
  避免 zip 被再次压缩；需要下载原始 zip 时可用 `actions/download-artifact@v8`
  的 `skip-decompress: true`。
- 本地打包：

```bash
git clone --depth 1 https://github.com/osm0sis/AnyKernel3.git AnyKernel3
cp configs/anykernel.sh AnyKernel3/anykernel.sh
cp kernel/out/arch/arm64/boot/Image.gz AnyKernel3/Image.gz
(cd AnyKernel3 && zip -r9 ../cannon-bakasu-AnyKernel3.zip * -x .git README.md '*placeholder')
```

## 8. 难点与解决方案

| 难点 | 现象 | 解决方案 |
| --- | --- | --- |
| BakaSU preinit runner | `/usr/bin/as: unrecognized option '-EL'` | 内核 Makefile 改 `-integrated-as` |
| FocalTech 固件缺失 | `focaltouch_flash.c` 找不到 `fw_sample.i` | 放真实固件到 `fts8719/include/firmware/` |
| SUSFS 4.14 API 差异 | `vma_lookup`、`mas_find`、`VMA_PAD_START` 等不存在 | 用 `find_vma`、`down_read`、`vma->vm_end` 等 4.14 API |
| fdinfo 编译错误 | `orig_flow:` 标签后声明变量 | 标签后加空语句 `;` |
| 隐藏符号漏项 | `/proc/kallsyms` 仍有 `susfs_show_*` | 从 `vmlinux` 也提取，更新 `kallsyms.c` |
| 隐藏符号过多 | 通用 static 符号被误隐藏 | 对比 vmlinux 与 BakaSU/SUSFS 对象的符号计数，剔除真实碰撞项（`scripts/report_symbol_collisions.py`） |
| modversions | 原厂模块报 `disagrees about version of symbol` | 检查 `struct kstat` 改动涉及的 5 个符号；实测模块是否引用 |
| VINTF 提示 | “您的设备内部出现了问题” | 隐藏 `SYSVIPC`、`IP6_NF_NAT` 的内嵌配置显示 |
| systemd 258+/263 | 容器启动失败 | 应用 backports 4.14 系列；确认 `pidfd_open`、`SO_BINDTOIFINDEX`、`STATX_MNT_ID` 等 |
| systemd stop 挂起 | login session / scope stop 超时 | `cgroup_events_show()` 输出 `frozen 0` |
| 4.14 配置缺失 | `CONFIG_ANDROID_PARANOID_NETWORK` 等不存在 | 忽略不存在的符号，按 4.14 Kconfig 逐项核对 |
| 旧式 LSM（4.14） | Baseband-guard 既没有 `DEFINE_LSM`，也没有可用的 `CONFIG_LSM` | 走上游 pre-5.1 路径：把 `bbg_cred` 嵌入 SELinux 的 `task_security_struct`，并在 `security/selinux/Makefile` 追加兼容宏 |
| AnyKernel3 二次压缩 | zip 被包进 artifact zip | `upload-artifact@v7` + `archive: false` |
| cgroup v2 限制 | CPU controller / freezer 不可用 | 使用 cgroup v1 |

## 9. 移植到其他 4.x 机型

1. 从目标机型源码开始，确认内核版本（4.9 / 4.14 / 4.19）和已有配置。
2. 先接入 BakaSU，确认能开机、root、sucompat 正常。
3. 再移植 SUSFS：按上游 GKI 补丁逐文件取用，按 4.x API 调整，补丁后用
   `scripts/kallsyms.c` 隐藏符号。
4. 加 Droidspaces 必选配置 → 补丁 02 → 可选配置 → backports（先 probe）。
5. 按目标 ROM 的 VINTF 矩阵检查并隐藏冲突项。
6. 接入 Baseband-guard：执行 `scripts/integrate_baseband_guard.sh`，确认 `CONFIG_BBG=y`；4.14 为旧式 LSM，必须按 pre-5.1 路径扩展 SELinux cred。
7. 配置 AnyKernel3（机型代号、`BLOCK`），用工作流或本地打包。
8. 每一步都真机验证，尤其注意原厂 vendor 模块、开机、root、SUSFS 隐藏和 VINTF 提示。

## 10. 验证清单

- [ ] 正常开机，`uname -r` 保持原厂版本串
- [ ] BakaSU root、模块加载正常
- [ ] SUSFS 各项功能正常
- [ ] `/proc/kallsyms` 中无 `ksu_` / `susfs_` 符号
- [ ] 无“您的设备内部出现了问题”提示
- [ ] `droidspaces check` 通过
- [ ] 容器（含 systemd）可启动，网络、cgroup 限制符合预期
- [ ] 原厂 WiFi / 蓝牙 / 相机 / TEE 等模块正常
- [ ] Baseband-guard 写入拦截按预期生效，且 BakaSU 的 su 域未被误判导致日常操作失败
