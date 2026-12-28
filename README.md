# 红米 Note 9 5G (cannon) 定制内核 · SukiSU-Nova + SUSFS

红米 Note 9 5G（M2007J22C，代号 **cannon**，联发科天玑 800U / MT6853）Android 11 定制内核。
基于小米开源 `cannon-r-oss`（Linux 4.14.186）改造，集成 **SukiSU-Nova** 与 **SUSFS v2.4.0**，
内核版本串伪装成 MIUI 12.5.9.0 原厂值，解决 Treble 设备的开机弹窗，WiFi / 蓝牙正常。

## 特性

- **SukiSU-Nova（KernelSU 分支）** — 内核侧源码取自 SukiSU-Nova `builtin-new` 分支 `5a3ec414`
- **SUSFS v2.4.0** — SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / INLINE_HOOK 全开
- **原厂内核版本串** — `uname -r`、`/proc/version` 与 MIUI 12.5.9.0 官方内核一致：`4.14.186-g5ed75200a55e`
- **无「您的设备内部出现了问题」开机弹窗**
- **WiFi / 蓝牙正常**
- `CONFIG_KALLSYMS_ALL=y`、`CONFIG_MODVERSIONS=y`、`CONFIG_DEBUG_FS` 关闭
- 只替换 boot 分区，不动 system / vendor

## 适用环境

| 项目 | 值 |
| --- | --- |
| 机型 | 红米 Note 9 5G（M2007J22C / cannon） |
| SoC | 联发科天玑 800U（MT6853） |
| 系统 | MIUI 12.5.9.0.RJECNXM（Android 11，线刷包 V12.5.9.0.R） |
| 内核基线 | Linux 4.14.186 · [MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource) `cannon-r-oss` @ `30fa96c9` |
| 编译工具链 | Ubuntu 22.04 · clang-13 / lld-13 / llvm-13 · aarch64-linux-gnu- binutils |
| boot 分区 | 64 MiB（0x4000000） |

## 下载与刷入

成品见 [Releases](https://github.com/wu841756369/cannon-kernel-susfs/releases)：

- `红米Note9 5G-cannon-SUSFS2-boot-v11.img` — 64 MiB 完整 boot 镜像（不裁剪）
- SHA-256：`cf2a2d5474a825d1cf8957a605570f1107e15aeadcb1182836ef5216cefd87b7`

> 注：GitHub 会把资产文件名里的中文/空格规范化，实际下载到本地的文件名为 `Note9.5G-cannon-SUSFS2-boot-v11.img`（同一个文件，SHA-256 相同）。

```bat
fastboot flash boot "红米Note9 5G-cannon-SUSFS2-boot-v11.img"
fastboot reboot
```

开机后安装 SukiSU-Nova 管理器 APK 并授权 root。

验证（可选）：

```bash
adb shell cat /proc/version
# Linux version 4.14.186-g5ed75200a55e (builder@c4-xm-ota-bd035.bj) (Android (6443078 based on r383902) clang version 11.0.1 (...), LLD 11.0.1 (...)) #1 SMP PREEMPT Mon Dec 27 20:14:12 CST 2021
```

## 仓库结构

```
cannon-kernel-susfs/
├── README.md
├── LICENSE                              GPL-2.0
├── patches/
│   └── cannon-4.14.186-susfs.patch      相对小米 cannon-r-oss 的全部改动（42 个修改 + 4 个新增文件）
├── configs/
│   ├── cannon-susfs.fragment            相对 cannon_user_defconfig 的配置改动
│   └── cannon_banner.txt                原厂 /proc/version 首行（打包时写入 padding）
└── scripts/
    ├── ensure_toolchain.sh              补齐 Ubuntu 22.04 编译工具链（clang-13 等）
    ├── setup_source.sh                  拉源码 + 接入 SukiSU-Nova + 打补丁 + 生成 .config
    ├── build.sh                         编译 Image.gz
    └── pack_boot.py                     用原厂 boot.img 重新打包（保留 ramdisk/dtb/vbmeta）
```

## 从源码编译

环境：Ubuntu 22.04 x86_64，约 20 GiB 磁盘、8 GiB 内存（4 线程约 15~25 分钟）。

```bash
git clone https://github.com/wu841756369/cannon-kernel-susfs.git
cd cannon-kernel-susfs

# 1) 工具链（clang-13 / lld-13 / llvm-13 / aarch64-linux-gnu-gcc / bc / ccache）
bash scripts/ensure_toolchain.sh

# 2) 拉源码（小米 cannon-r-oss + SukiSU-Nova）、打补丁、生成 .config
bash scripts/setup_source.sh "$HOME/cannon-kernel"

# 3) 编译
bash scripts/build.sh "$HOME/cannon-kernel/kernel" Image.gz
# 产物: $HOME/cannon-kernel/kernel/out/arch/arm64/boot/Image.gz

# 4) 打包（自备 V12.5.9.0.R 线刷包里的原厂 boot.img）
python3 scripts/pack_boot.py <原厂boot.img> \
  "$HOME/cannon-kernel/kernel/out/arch/arm64/boot/Image.gz" \
  "红米Note9 5G-cannon-SUSFS2-boot-v11.img" \
  configs/cannon_banner.txt
```

`pack_boot.py`：解析原厂 boot（header v2），保留原厂 ramdisk / dtb / recovery_dtbo 与 AVB0 vbmeta blob，
替换 kernel 后重建 header、SHA1 与 AVB footer，并把 banner 写进尾部 padding；输出与原厂 boot 等大（64 MiB）。

## 关键改动 / 踩坑记录

### 1. 开机弹「您的设备内部出现了问题」——根因是 VINTF，不是构建指纹

Treble 设备上 `Build.isBuildConsistent()` 不只看 `ro.build.fingerprint` 等三个指纹，而是走
`VintfObject.verifyWithoutAvb()` 校验 `VINTF compatibility_matrix`。
`/system/etc/vintf/compatibility_matrix.5.xml` 的 4.14.180 level-5 段对内核配置有硬性要求：
`CONFIG_MODVERSIONS=y`、`CONFIG_DEBUG_FS` 关闭。

- 开源树默认编出来的 `.config` 里 `CONFIG_DEBUG_FS=y`、`CONFIG_MODVERSIONS` 被关掉 → 必弹窗
- 开 `CONFIG_MODVERSIONS=y` + 关 `CONFIG_DEBUG_FS` 后弹窗消失

走过的死路（别再试）：

- 改 `/system/build.prop` 的 `ro.build.fingerprint`（三指纹一致后照样弹）
- 往 boot ramdisk 注入 `/debug_ramdisk/prop`（first-stage init 挂载 system 后 rootfs 被清空，无效）

### 2. 开了 MODVERSIONS，原厂闭源模块反而装不上 → 放行 CRC

`CONFIG_MODVERSIONS=y` 后，原厂闭源 vendor 模块（`wlan_drv_gen4m` / `wmt_drv` / `bt` 等 `.ko`）是按官方
内核的 `Module.symvers` 编译的，CRC 与开源树编出来的符号对不上，加载时报
`disagrees about version of symbol module_layout`。

处理（`kernel/module.c` 等）：

- `check_version()` 的 `bad_version` 分支改为无条件 `return 1`（只打警告、直接放行）
- `check_modinfo()` 去掉整段 vermagic 校验（本树用 clang-13 编译时 `get_modinfo("vermagic")` 那段被
  误编译成恒 `-ENOEXEC`，所有带 `.modinfo` 的原厂模块都会 `Exec format error`）
- `include/linux/vermagic.h`：`MODULE_VERMAGIC_MODVERSIONS` 固定为 `"modversions "`

### 3. 原厂内核版本串伪装

`init/version.c` 把 `linux_banner` / `init_uts_ns` 的 release、version、编译信息全部硬编码为
MIUI 12.5.9.0 原厂值（`4.14.186-g5ed75200a55e` 等），不改 `.scmversion`。

### 4. 关 CFI / LTO 后的 ABI 对齐（不补会 WiFi 崩、模块 init 不跑）

- `include/linux/device.h`：在 `dma_ops` 前补 8 字节 `void *__abi_pad_pins`。
  出厂内核头文件的 `struct device` 在这比开源树多一个指针槽；不补的话 `wlan_drv_gen4m` 的
  `mtk_axi_probe` 按出厂偏移读 `dma_ops` / `dma_mask` 拿错指针直接崩
- `include/linux/module.h`：`CONFIG_CFI_CLANG` 关闭时保留 `void *cfi_check_placeholder` 占位，
  否则 vendor 模块 `mod->init` 偏移错位读到 NULL，`do_init_module` 静默跳过 init（模块不加载）
- `kernel/cfi_stub.c`：导出空实现 `__cfi_slowpath()`，让 CFI 编译的原厂模块能加载

### 5. 其它适配

- `include/linux/sched.h`：`task_struct` 增加 `susfs_task_state`（SUSFS 需要）
- `drivers/power/supply/mediatek/battery_cannon/mtk_battery.c`：FG 守护进程首次上报前
  `BAT_CAPACITY=-1` 会让 UI 显示 1%，越界时用 `gm.soc` 兜底
- `Makefile`：clang-13 下追加 `-Wno-error` 等告警豁免；`arch/arm64/Makefile`：`all: Image.gz`，不编 dtbs
- `arch/arm64/lib/memcpy.S` / `memmove.S` / `memset.S`：删 `.weak`（LLVM 集成汇编器下编不过）
- `drivers/media/platform/mtk-vcu/Makefile`：`mtk_vcodec_mem.o` 重复链接
- `fs/susfs.c`、`include/linux/susfs*.h`、`fs/*`、`scripts/kallsyms.c` 等：SUSFS v2.4.0 补丁
- `drivers/kernelsu/`：SukiSU-Nova 内核侧整目录，未打进 patch —— `setup_source.sh` 会 clone
  [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova) 并软链到 `drivers/kernelsu`

## 许可与致谢

- 内核衍生代码按 GPL-2.0 发布，见 [LICENSE](LICENSE)
- 内核源码：[MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource)（`cannon-r-oss`）
- SukiSU-Nova：[SukiSU-Nova/SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)
- SUSFS：[simonpunk/susfs4ksu](https://github.com/simonpunk/susfs4ksu)（v2.4.0）
- KernelSU：[tiann/KernelSU](https://github.com/tiann/KernelSU)
