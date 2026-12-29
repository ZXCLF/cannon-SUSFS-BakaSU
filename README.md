# 红米 Note 9 5G (cannon) · BakaSU + SUSFS + Droidspaces

红米 Note 9 5G（M2007J22C，代号 **cannon**，联发科天玑 800U / MT6853）Android 11 内核。
基于小米开源 `cannon-r-oss`（Linux 4.14.186）改造，集成 **BakaSU**、**SUSFS v2.4.0**、**Droidspaces** 所需内核特性，并通过 **AnyKernel3** 打包。

## 支持的功能

- **root（BakaSU）** — 集成 BakaSU 内核侧（当前 pin 到 dev `745447ad`，含 SELinux hide 修复），刷入后安装 BakaSU 管理器 APK 即可授权 root
- **SUSFS v2.4.0** — SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / PRIORITY_UID_FILTER；日志支持开启（`ksu_susfs enable_log 0|1`）
- **Droidspaces 非 GKI 支持** — 必选与可选内核配置、`droidspaces-backports` 4.14 系列（pidfd、SO_BINDTOIFINDEX、STATX_MNT_ID、faccessat2、close_range、nexthop 等）以及 cgroup `frozen 0` 修复
- **VINTF 兼容** — 内核内嵌配置中隐藏 `CONFIG_SYSVIPC` 和 `CONFIG_IP6_NF_NAT`（实际功能保留），通过 Android 9/10/11 兼容性矩阵检查
- **原厂内核版本串** — `uname -r`、`/proc/version` 显示为 `4.14.186-g5ed75200a55e`
- **兼容原厂闭源 vendor 模块** — 无线、蓝牙、相机、电池等原厂 `.ko` 可正常加载
- **AnyKernel3 刷机包** — 工作流自动生成 `cannon-bakasu-AnyKernel3.zip`，无需原厂 boot.img
- `CONFIG_KALLSYMS_ALL=y`、`CONFIG_MODVERSIONS=y`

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

产物由 GitHub Actions 生成（Artifacts，默认 90 天过期）：

- `cannon-bakasu-AnyKernel3.zip` — AnyKernel3 刷机包，推荐
- `cannon-bakasu-Image.gz` — 内核镜像
- `ksu-susfs-symbols` — 隐藏符号列表

当前构建（run `52552472660`）校验值：

```text
cannon-bakasu-AnyKernel3.zip  SHA-256: 5ed68d5c24bc041174ca675e45718e93599643270f9c42f6bfaf64ae41c8e89b
cannon-bakasu-Image.gz        SHA-256: 7c01fef5b3294cf7f349c26e95a44844ae990f4e42a99611b0a2fcb0d7f99251
```

> 上传时使用 `archive: false`，工件名即文件名 `cannon-bakasu-AnyKernel3.zip`。
> 如需 boot.img，可用仓库的 `scripts/pack_boot.py` 配合原厂 `boot.img` 生成。

刷入 AnyKernel3 zip（TWRP → Install zip，或支持 AnyKernel3 的工具）：

```text
cannon-bakasu-AnyKernel3.zip
```

或刷 boot.img：

```bat
fastboot flash boot cannon-SUSFS2-boot-v12-bakasu.img
fastboot reboot
```

开机后安装 BakaSU 管理器 APK 并授权 root。

验证（可选）：

```bash
adb shell cat /proc/version
# Linux version 4.14.186-g5ed75200a55e ...

adb shell su -c 'zcat /proc/config.gz | grep -E "SYSVIPC|IP6_NF_NAT"'
# 显示 n（实际内核功能仍启用，仅内嵌配置被隐藏以通过 VINTF）
```

## 仓库结构

```
cannon-SukiSU-Nova/
├── .github/workflows/build.yml       GitHub Actions：编译 + 符号提取 + AnyKernel3 打包
├── README.md
├── LICENSE
├── patches/
│   ├── cannon-4.14.186-susfs-bakasu.patch   当前完整补丁（SUSFS + Droidspaces + VINTF）
│   └── cannon-4.14.186-susfs.patch          旧 SukiSU 补丁（历史保留）
├── configs/
│   ├── cannon-susfs.fragment       内核配置片段（SUSFS + Droidspaces）
│   ├── anykernel.sh                AnyKernel3 配置（cannon）
│   └── cannon_banner.txt           内核版本信息首行
├── docs/
│   ├── release-v12.md
│   └── susfs-v2.4.0-diff-checklist.md
└── scripts/
    ├── ensure_toolchain.sh
    ├── setup_source.sh
    ├── build.sh
    └── pack_boot.py
```

## 从源码编译

环境：Ubuntu 22.04 x86_64，约 20 GiB 磁盘、8 GiB 内存。

```bash
git clone https://github.com/ZXCLF/cannon-SukiSU-Nova.git
cd cannon-SukiSU-Nova

# 1) 工具链
bash scripts/ensure_toolchain.sh

# 2) 拉源码（小米 cannon-r-oss + BakaSU）、打补丁、生成 .config
bash scripts/setup_source.sh "$HOME/cannon-kernel"

# 3) 编译
bash scripts/build.sh "$HOME/cannon-kernel/kernel" Image.gz

# 4) 打包（自备 V12.5.9.0.R 线刷包里的原厂 boot.img）
python3 scripts/pack_boot.py <原厂boot.img> \
  "$HOME/cannon-kernel/kernel/out/arch/arm64/boot/Image.gz" \
  cannon-SUSFS2-boot-v12-bakasu.img \
  configs/cannon_banner.txt
```

工作流会自动完成：克隆内核 / BakaSU / AnyKernel3、应用补丁、配置、编译、提取符号、打包 AnyKernel3 zip。

## 已知限制

- 4.14 的 cgroup v2 没有 CPU controller 和 freezer，容器 CPU 限制需要走 cgroup v1
- VINTF 隐藏只改内嵌配置（`/proc/config.gz` 显示 `n`），实际功能保留；换其他 ROM 时需按该 ROM 的兼容性矩阵重新检查
- `pack_boot.py` 不重新签名 AVB，依赖已解锁 Bootloader；AnyKernel3 会保留原 boot 的 AVB 处理
- 原厂 vendor 模块若引用了因结构变化而 CRC 改变的符号可能无法加载；当前设备已验证 WiFi/蓝牙/相机/TEE 正常

## 许可与致谢

- 内核衍生代码按 GPL-2.0 发布，见 [LICENSE](LICENSE)
- 内核源码：[MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource)（`cannon-r-oss`）
- BakaSU：[Baka-SU/BakaSU](https://github.com/Baka-SU/BakaSU)
- SUSFS：[simonpunk/susfs4ksu](https://github.com/simonpunk/susfs4ksu)（v2.4.0）
- KernelSU：[tiann/KernelSU](https://github.com/tiann/KernelSU)
- Droidspaces：[ravindu644/Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS)、[Droidspaces/droidspaces-backports](https://github.com/Droidspaces/droidspaces-backports)
- AnyKernel3：[osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
