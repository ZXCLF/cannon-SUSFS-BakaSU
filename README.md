# 红米 Note 9 5G (cannon) 定制内核 · SukiSU-Nova + SUSFS

红米 Note 9 5G（M2007J22C，代号 **cannon**，联发科天玑 800U / MT6853）Android 11 定制内核。
基于小米开源 `cannon-r-oss`（Linux 4.14.186）改造，集成 **SukiSU-Nova** 与 **SUSFS v2.4.0**。

## 支持的功能

- **root（SukiSU-Nova）** — 集成 KernelSU 分支 SukiSU-Nova 内核侧，刷入后安装 SukiSU-Nova 管理器 APK 即可授权 root
- **SUSFS v2.4.0** — SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / INLINE_HOOK
- **原厂内核版本串** — `uname -r`、`/proc/version` 显示为 `4.14.186-g5ed75200a55e`，与 MIUI 12.5.9.0 官方内核一致
- **兼容原厂闭源 vendor 模块** — 无线、蓝牙、相机、电池等原厂 `.ko` 可按原厂方式加载
- `CONFIG_KALLSYMS_ALL=y`、`CONFIG_MODVERSIONS=y`
- **只替换 boot 分区** — 不改 system / vendor，可随时刷回原厂 boot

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

成品见 [Releases](https://github.com/wu841756369/cannon-SukiSU-Nova/releases)：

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
cannon-SukiSU-Nova/
├── README.md
├── LICENSE                              GPL-2.0
├── patches/
│   └── cannon-4.14.186-susfs.patch      相对小米 cannon-r-oss 的全部源码改动
├── configs/
│   ├── cannon-susfs.fragment            相对 cannon_user_defconfig 的配置改动
│   └── cannon_banner.txt                内核版本信息首行（打包时写入 padding）
└── scripts/
    ├── ensure_toolchain.sh              补齐 Ubuntu 22.04 编译工具链（clang-13 等）
    ├── setup_source.sh                  拉源码 + 接入 SukiSU-Nova + 打补丁 + 生成 .config
    ├── build.sh                         编译 Image.gz
    └── pack_boot.py                     用原厂 boot.img 重新打包（保留 ramdisk/dtb/vbmeta）
```

## 从源码编译

环境：Ubuntu 22.04 x86_64，约 20 GiB 磁盘、8 GiB 内存（4 线程约 15~25 分钟）。

```bash
git clone https://github.com/wu841756369/cannon-SukiSU-Nova.git
cd cannon-SukiSU-Nova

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
替换 kernel 后重建 header、SHA1 与 AVB footer，输出与原厂 boot 等大（64 MiB）。

## 许可与致谢

- 内核衍生代码按 GPL-2.0 发布，见 [LICENSE](LICENSE)
- 内核源码：[MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource)（`cannon-r-oss`）
- SukiSU-Nova：[SukiSU-Nova/SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)
- SUSFS：[simonpunk/susfs4ksu](https://github.com/simonpunk/susfs4ksu)（v2.4.0）
- KernelSU：[tiann/KernelSU](https://github.com/tiann/KernelSU)
