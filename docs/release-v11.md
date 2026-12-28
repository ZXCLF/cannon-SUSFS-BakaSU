## 红米 Note 9 5G (cannon) 定制内核 v11

**SukiSU-Nova + SUSFS v2.4.0 · Linux 4.14.186 · 原厂版本串 · WiFi / 蓝牙正常 · 无开机弹窗**

### 下载

| 文件 | 说明 |
| --- | --- |
| `红米Note9 5G-cannon-SUSFS2-boot-v11.img` | 64 MiB 完整 boot 镜像（不裁剪） |

SHA-256：

```text
cf2a2d5474a825d1cf8957a605570f1107e15aeadcb1182836ef5216cefd87b7
```

### 刷入

```bat
fastboot flash boot "红米Note9 5G-cannon-SUSFS2-boot-v11.img"
fastboot reboot
```

开机后安装 SukiSU-Nova 管理器 APK 授予 root 即可。

### 适用环境

- 红米 Note 9 5G（M2007J22C / cannon），MIUI 12.5.9.0.RJECNXM（Android 11）
- boot 分区 64 MiB

### 内核信息

- 基线：小米开源 `cannon-r-oss`，commit `30fa96c9`（Linux 4.14.186）
- 内核版本串：`4.14.186-g5ed75200a55e`（与官方内核完全一致）
- SukiSU-Nova：`5a3ec414`（`builtin-new` 分支）
- SUSFS：v2.4.0（SUS_PATH / SUS_MOUNT / SUS_KSTAT / SUS_MAP / SPOOF_UNAME / SPOOF_CMDLINE_OR_BOOTCONFIG / OPEN_REDIRECT / HIDE_KSU_SUSFS_SYMBOLS / INLINE_HOOK 全开）
- 关键配置：`CONFIG_MODVERSIONS=y`、`CONFIG_DEBUG_FS` 关闭、`CONFIG_KALLSYMS_ALL=y`、`CONFIG_KSU=y`、`CONFIG_KSU_SUSFS=y`

### 源码

- 完整补丁：`patches/cannon-4.14.186-susfs.patch`（相对小米原厂 cannon-r-oss，含新增文件）
- 编译 / 打包脚本：仓库 `scripts/` 目录
- 详细说明：仓库 `README.md`
