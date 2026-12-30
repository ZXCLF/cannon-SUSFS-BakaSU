# 红米 Note 9 5G (cannon) · BakaSU + SUSFS + Droidspaces

红米 Note 9 5G（M2007J22C，代号 **cannon**，联发科天玑 800U / MT6853）Android 11 内核。
基于小米开源 `cannon-r-oss`（Linux 4.14.186）改造，集成 **BakaSU**、**SUSFS v2.4.0**、**Droidspaces** 所需内核特性与 **Baseband-guard**，并通过 **AnyKernel3** 打包。

## 支持的功能

- **root（BakaSU）** — 集成 BakaSU 内核侧（当前 pin 到 dev `745447ad`，含 SELinux hide 修复），刷入后安装 BakaSU 管理器 APK 即可授权 root
- **SUSFS v2.4.0** — SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / PRIORITY_UID_FILTER；日志支持开启（`ksu_susfs enable_log 0|1`）
- **NoMount v2.4.1（内置）** — VFS 路径重定向 / 文件注入 / 白名单（whiteout）/ opaque 目录，不产生挂载；内核侧 built-in（`CONFIG_NOMOUNT=y`），用户态直接使用 NoMount 官方 v2.4.1 模块 ZIP
- **Droidspaces 非 GKI 支持** — 必选与可选内核配置、`droidspaces-backports` 4.14 系列（pidfd、SO_BINDTOIFINDEX、STATX_MNT_ID、faccessat2、close_range、nexthop 等）以及 cgroup `frozen 0` 修复
- **Baseband-guard（LSM）** — 防止未受信任进程写入白名单之外的块设备（基带、NV、persist 等关键分区）；boot / recovery 默认放行，可通过 `CONFIG_BBG_BLOCK_BOOT` / `CONFIG_BBG_BLOCK_RECOVERY` 额外保护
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
- `symbol-collision-report` — 隐藏名单与内核其他对象的符号重名检查报告

> 上传时使用 `archive: false`，工件名即文件名 `cannon-bakasu-AnyKernel3.zip`。具体构建的 SHA-256 见对应 Actions 运行页面。

刷入 AnyKernel3 zip（TWRP → Install zip，或支持 AnyKernel3 的工具）：

```text
cannon-bakasu-AnyKernel3.zip
```

开机后安装 BakaSU 管理器 APK 并授权 root。

验证（可选）：

```bash
adb shell cat /proc/version
# Linux version 4.14.186-g5ed75200a55e ...

adb shell su -c 'zcat /proc/config.gz | grep -E "SYSVIPC|IP6_NF_NAT"'
# 显示 n（实际内核功能仍启用，仅内嵌配置被隐藏以通过 VINTF）
```

## 手动触发工作流（可选功能）

在 Actions → `Build cannon BakaSU kernel` → `Run workflow` 中可以选择：

| 输入项 | 取值 | 默认 | 说明 |
| --- | --- | --- | --- |
| `bakasu_susfs` | true / false | true | 是否编译 BakaSU + SUSFS v2.4.0（两者绑定）；关闭后内核不含 root |
| `droidspaces` | off / mandatory / mandatory+optional / mandatory+optional+backports | mandatory+optional+backports | Droidspaces 支持级别；非 off 级别都会应用必选的 cgroup prefix 补丁，最后一级额外应用 `droidspaces-backports` 与 cgroup `frozen 0` 修复 |
| `nomount` | true / false | true | 是否内置 NoMount v2.4.1 |
| `vintf` | true / false | true | 是否隐藏 `CONFIG_SYSVIPC` / `CONFIG_IP6_NF_NAT` 的内嵌配置 |
| `baseband_guard` | true / false | true | 是否接入 Baseband-guard LSM（`CONFIG_BBG=y`） |

push 到 `main` 触发时忽略这些输入，始终按默认值（全部启用）构建。

## 仓库结构

```
cannon-SukiSU-Nova/
├── .github/workflows/build.yml       GitHub Actions：编译 + 符号提取 + AnyKernel3 打包
├── README.md
├── LICENSE
├── patches/
│   ├── cannon-4.14.186-base.patch           基础补丁（BakaSU + SUSFS + 设备修复）
│   ├── cannon-4.14.186-droidspaces.patch    Droidspaces 必选补丁（cgroup prefix）
│   ├── cannon-4.14.186-droidspaces-backports.patch  Droidspaces backports + cgroup frozen 修复
│   ├── cannon-4.14.186-vintf.patch          VINTF 内嵌配置隐藏
│   ├── cannon-4.14.186-susfs-bakasu.patch   全量单文件补丁（本地 setup_source 使用）
│   └── cannon-4.14.186-susfs.patch          旧 SukiSU 补丁（历史保留）
├── configs/
│   ├── cannon-base.fragment         基础内核配置
│   ├── cannon-bakasu.fragment       BakaSU + SUSFS 配置
│   ├── cannon-nomount.fragment      NoMount 配置
│   ├── cannon-baseband-guard.fragment  Baseband-guard 配置
│   ├── droidspaces-mandatory.fragment  Droidspaces 必选配置
│   ├── droidspaces-optional.fragment   Droidspaces 可选配置
│   ├── cannon-vintf.fragment        VINTF（IKCONFIG）配置
│   ├── cannon-susfs.fragment        全量聚合配置（本地 setup_source 使用）
│   ├── anykernel.sh                AnyKernel3 配置（cannon）
│   └── cannon_banner.txt           内核版本信息首行
├── third_party/
│   ├── nomount/                    NoMount v2.4.1 内核源码（Kconfig/Makefile/nomount.c/.h）
│   └── baseband-guard/             Baseband-guard 内核源码（LSM，vendored）
├── docs/
│   ├── release-v12.md
│   ├── susfs-v2.4.0-diff-checklist.md
│   └── porting-guide.md
└── scripts/
    ├── ensure_toolchain.sh
    ├── setup_source.sh
    ├── integrate_nomount.sh        接入 NoMount（复制 fs/nomount + Makefile/Kconfig）
    ├── integrate_baseband_guard.sh 接入 Baseband-guard（旧式 LSM cred 扩展）
    ├── report_symbol_collisions.py 生成隐藏符号重名报告（CI 用）
    ├── compose_config.sh           按功能开关组合配置片段
    └── build.sh
```

## 从源码编译

环境：Ubuntu 22.04 x86_64，约 20 GiB 磁盘、8 GiB 内存。

```bash
git clone https://github.com/ZXCLF/cannon-SUSFS-BakaSU.git
cd cannon-SukiSU-Nova

# 1) 工具链
bash scripts/ensure_toolchain.sh

# 2) 拉源码（小米 cannon-r-oss + BakaSU）、打补丁、生成 .config
bash scripts/setup_source.sh "$HOME/cannon-kernel"

# 3) 编译
bash scripts/build.sh "$HOME/cannon-kernel/kernel" Image.gz

# 4) 打包 AnyKernel3（可选，本地）
git clone --depth 1 https://github.com/osm0sis/AnyKernel3.git AnyKernel3
cp configs/anykernel.sh AnyKernel3/anykernel.sh
cp "$HOME/cannon-kernel/kernel/out/arch/arm64/boot/Image.gz" AnyKernel3/Image.gz
(cd AnyKernel3 && zip -r9 ../cannon-bakasu-AnyKernel3.zip * -x .git README.md '*placeholder')
```

工作流会自动完成：克隆内核 / BakaSU / AnyKernel3、按选项应用补丁、接入 NoMount 与 Baseband-guard、组合配置、编译、提取符号、打包 AnyKernel3 zip。

## 已知限制

- 4.14 的 cgroup v2 没有 CPU controller 和 freezer，容器 CPU 限制需要走 cgroup v1
- VINTF 隐藏只改内嵌配置（`/proc/config.gz` 显示 `n`），实际功能保留；换其他 ROM 时需按该 ROM 的兼容性矩阵重新检查
- 原厂 vendor 模块若引用了因结构变化而 CRC 改变的符号可能无法加载；当前设备已验证 WiFi/蓝牙/相机/TEE 正常
- Baseband-guard 通过 LSM 钩子和 SELinux cred 域判断阻止写入；`su` / `magisk` / `ksu` 域会被标记为不受信任。CI 只验证编译，实际拦截效果和与 BakaSU 的域兼容性需真机验证
- 默认 `CONFIG_BBG_BLOCK_BOOT` / `CONFIG_BBG_BLOCK_RECOVERY` 未开启，因此仍允许在 Android 内写 boot / recovery；需要额外保护时再开启对应配置

## 移植参考

面向其他 4.x 内核的移植过程、难点与解决方案见 [docs/porting-guide.md](docs/porting-guide.md)。

## 许可与致谢

- 内核衍生代码按 GPL-2.0 发布，见 [LICENSE](LICENSE)
- 内核源码：[MiCode/Xiaomi_Kernel_OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource)（`cannon-r-oss`）
- fw_sample.i：[xiaomi-mt6853-devs/android_kernel_xiaomi_cannon](https://github.com/xiaomi-mt6853-devs/android_kernel_xiaomi_cannon)
- BakaSU：[Baka-SU/BakaSU](https://github.com/Baka-SU/BakaSU)
- 本仓库上游：[wu841756369/cannon-SukiSU-Nova](https://github.com/wu841756369/cannon-SukiSU-Nova)
- SUSFS：[simonpunk/susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu)（v2.4.0）
- KernelSU：[tiann/KernelSU](https://github.com/tiann/KernelSU)
- NoMount：[maxsteeel/nomount](https://github.com/maxsteeel/nomount)（v2.4.1，内核源码 vendored）
- Baseband-guard：[vc-teahouse/Baseband-guard](https://github.com/vc-teahouse/Baseband-guard)（内核源码 vendored，commit `48d9fde`）
- Droidspaces：[ravindu644/Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS)、[Droidspaces/droidspaces-backports](https://github.com/Droidspaces/droidspaces-backports)
- VINTF 配置隐藏相关：[cctv18/oppo_oplus_realme_sm8650](https://github.com/cctv18/oppo_oplus_realme_sm8650)
- AnyKernel3：[osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
