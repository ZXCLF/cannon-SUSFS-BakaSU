## 红米 Note 9 5G (cannon) 定制内核 v12

**BakaSU + SUSFS v2.4.0 + Droidspaces · Linux 4.14.186 · 原厂版本串**

### 下载

产物由 GitHub Actions 生成（Artifacts，默认 90 天过期）：

| 文件 | 说明 |
| --- | --- |
| `cannon-bakasu-AnyKernel3.zip` | AnyKernel3 刷机包（推荐） |
| `cannon-bakasu-Image.gz` | 内核镜像 |

当前构建（run `52552472660`）SHA-256：

```text
cannon-bakasu-AnyKernel3.zip  5ed68d5c24bc041174ca675e45718e93599643270f9c42f6bfaf64ae41c8e89b
cannon-bakasu-Image.gz        7c01fef5b3294cf7f349c26e95a44844ae990f4e42a99611b0a2fcb0d7f99251
```

用同一 `Image.gz` 打包的 boot 镜像（64 MiB，本地用 `scripts/pack_boot.py` 生成）：

```text
cannon-SUSFS2-boot-v12-bakasu.img  ef89228bce67ce15b11bf1c29f2898debf17759d8b135f41b45c6cba22e19104
```

### 刷入

```text
TWRP → Install zip → cannon-bakasu-AnyKernel3.zip
```

或：

```bat
fastboot flash boot cannon-SUSFS2-boot-v12-bakasu.img
fastboot reboot
```

开机后安装 BakaSU 管理器 APK 并授权 root。

### 适用环境

- 红米 Note 9 5G（M2007J22C / cannon），MIUI 12.5.9.0.RJECNXM（Android 11）
- boot 分区 64 MiB

### 内核信息

- 基线：小米开源 `cannon-r-oss`，commit `30fa96c9`（Linux 4.14.186）
- 内核版本串：`4.14.186-g5ed75200a55e`（与官方内核完全一致）
- BakaSU：`745447ad`（dev 分支，含 SELinux hide 修复）
- SUSFS：v2.4.0（SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / PRIORITY_UID_FILTER 全开，ENABLE_LOG 开启）
- Droidspaces：非 GKI 必选 + 可选内核配置；`droidspaces-backports` 4.14 系列（11 个补丁）+ cgroup `frozen 0` 修复
- VINTF：内嵌配置隐藏 `CONFIG_SYSVIPC` / `CONFIG_IP6_NF_NAT`
- 关键配置：`CONFIG_MODVERSIONS=y`、`CONFIG_DEBUG_FS` 关闭、`CONFIG_KALLSYMS_ALL=y`、`CONFIG_KSU=y`、`CONFIG_KSU_SUSFS=y`

### 源码

- 完整补丁：`patches/cannon-4.14.186-susfs-bakasu.patch`（相对小米原厂 cannon-r-oss，含新增文件）
- 编译 / 打包脚本：仓库 `scripts/` 目录
- AnyKernel3 配置：`configs/anykernel.sh`
- 详细说明：仓库 `README.md`
