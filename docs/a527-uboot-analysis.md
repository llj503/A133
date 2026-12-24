# `lcdyk0517/a527-u-boot` 用于 Powkiddy V20 / A133P 的可行性分析

- 分析对象：<https://github.com/lcdyk0517/a527-u-boot>
- 分析时间：2026-12-23
- 仓库 HEAD：`b92109ec1e32c62107da94dde7b788808a4ff5e1`
- 目标设备：Powkiddy V20，Allwinner A133P（`sun50iw10p1`），当前引导为自编译 U-Boot 2018.05。

## 结论

> **2026-12-24 后续结果：已完成适配并真机验证通过。** 基于本仓库 2018.07 源码编译的 U-Boot 2018.07 已通过 `boot_package` 刷入 V20，正常进入 Linux 6.6 Debian；完整步骤、补丁与校验值见 [v20-uboot-2018.07-a133.md](v20-uboot-2018.07-a133.md)。以下保留 2026-12-23 的原始可行性分析。

**不能直接使用仓库中的 A527 成品；源码层面保留有 A133 支持，可以移植编译；原始 2018.07 编译产物 602,196 B 超出旧 884,736 B `boot_package`，需要裁剪配置（并补上 `CONFIG_OF_BOARD` 的 Android DTB 加载）后才能替换。**

分三层：

1. **A527 预编译产物全部不能用于 A133P**：SoC、BL31、SCP、board.dtb、boot0、18MB bootarea 布局均针对 A527（`sun55iw3p1`）。
2. **源码可以编译出 A133P 的 U-Boot**：仓库基于 `radxa/u-boot` 的 `2018.07-aw2501`，仍带 `sun50iw10p1` 通用代码；用 V20 当前 defconfig 实测编译成功，产物版本串为 `U-Boot 2018.07`。
3. **不能直接打进 V20 现有 `boot_package.fex`**：新 U-Boot 602,196 B，加上现有 monitor/scp/dtb 后总大小约 907,624 B，超过 V20 固定 884,736 B 的 boot_package 约 22,888 B；需要先裁剪至少约 23 KB 或调整打包布局。

## 仓库结构分析

- `src/`：U-Boot **2018.07-aw2501**，基线为 `radxa/u-boot` 的 `cubie-aiot-v1.4.6`（README 标注 commit `4c7078c`）。
- `configs/sun55iw3p1_actionpi_defconfig`：ActionPi（A527）专用。
- `device-a527/configs/a527_pro2/`：A527 板级 `uboot-board.dts`、`sys_config.fex`。
- 预编译文件及指纹前缀：
  - `prebuilt/boot0_sdcard.bin`：`5f9559df...`（A527）
  - `prebuilt/bl31-a527.bin`：`66b1a8ed...`（A527）
  - `prebuilt/scp-a527-a527_pro2.bin`：`36d1f982...`（A527）
  - `prebuilt/board.dtb`：`c18e8310...`（A527）
  - `prebuilt/bootarea-orig-18m.img`：`a68a7cdc...`（A527 18MB bootarea 布局）
- README 中 bootarea 结构为 A527/18MB 布局，与 V20 当前 GPT 分区（p1 boot、p2 env、p3 env-redund、p4 boot-resource、p5 rootfs）不兼容。

### 仓库中存在的 `sun50iw10p1`（A133）支持

- `arch/arm/mach-sunxi/board_sun50iw10.c`
- `arch/arm/mach-sunxi/clock_sun50iw10.c`
- `drivers/clk/sunxi/clk-sun50iw10.c`
- `include/configs/sun50iw10p1.h`
- 多个 `configs/sun50iw10p1_*_defconfig`

这些是通用 A133 支持，不是 V20 专用；仓库没有 V20 的 board DTS/FEX，也没有维护过 V20 配置。

## 实测编译验证

在 WSL 中浅克隆到 `/home/llj503/a527-uboot-analysis` 后：

1. 复制当前 V20 已验证 defconfig 到新仓库：

```bash
cp /home/llj503/v20-selfbuild/u-boot-2018/configs/sun50iw10p1_v20_defconfig \
   /home/llj503/a527-uboot-analysis/src/configs/sun50iw10p1_v20_defconfig
```

2. 复用 SDK 自带交叉工具链 `gcc-linaro-7.2.1-2017.11-x86_64_arm-linux-gnueabi`（在 `tools/toolchain/` 建软链接）。
3. 构建参数：`ARCH=arm`、`HOSTCFLAGS=-fcommon`，执行 `make -j`。

结果：

- 编译**成功**，生成 `src/u-boot.bin`，大小 **602,196 B**；
- SHA256：`e3fd63176fb9d3de61651eeaa43071664b212fab8c1cf61c9daef010190f173b`；
- `strings` 版本串：`U-Boot 2018.07 (Dec 23 2026 - 00:46:38 +0000) Allwinner Technology`；
- 未做任何真机烧录/启动测试。
- 备注：`u-boot-sun50iw10p1.bin` 的复制目标路径异常（`//bin/...` Permission denied）被 make 忽略，不影响 `u-boot.bin`。

对比当前已验证 V20 U-Boot 2018.05：

| 项目 | 当前 2018.05 | 新仓库 2018.07 |
|---|---|---|
| `u-boot.bin` 大小 | 560,180 B（交付版 559,220 B） | 602,196 B |
| 版本串 | `U-Boot 2018.05` | `U-Boot 2018.07` |
| 真机验证 | 已验证启动 6.6、显示、ADB | 无 |

## 打包大小限制（关键）

V20 现有 `boot_package.fex` 固定长度 **884,736 B**：

| 文件 | 大小 |
|---|---:|
| `monitor.bin` | 70,412 B |
| `scp.bin` | 81,928 B |
| `dtb.bin` | 153,088 B |
| 当前 `u-boot.bin` | 560,180 B |
| 当前合计 | 865,608 B（余约 19,128 B） |
| 新 `u-boot.bin`（2018.07） | 602,196 B |
| 新合计 | **907,624 B（超出约 22,888 B）** |

说明：上表未计 boot_package 头部/对齐开销；当前 865,608 B 已经非常贴近 884,736 B，因此新 U-Boot 必然需要裁剪配置（至少约 23 KB+ 余量）或调整 boot0/package 布局。

## 不能直接替换的原因汇总

1. **A527 专用 blob 不兼容**：不能使用仓库的 boot0、BL31、SCP、board.dtb、bootarea 镜像。
2. **没有 V20 板级配置**：仓库没有 V20 的 PMIC、电源、按键、显示 FEX/DTS；V20 只能沿用现有 A133 boot0、现有 monitor/scp/dtb 与 V20 env。
3. **boot_package 空间不足**：2018.07 编译产物比当前 2018.05 大约 42 KB，打包后超出 884,736 B 上限约 23 KB。
4. **兼容性未验证**：新 U-Boot 对 V20 现有 env、`boot_normal`、boot.img 内嵌 DTB、`sunxi_replace_fdt` 行为尚未真机验证。
5. **收益不明确**：仓库对 A527 的改动主要是 DRM/DSI 面板驱动、充电显示、`sunxi_replace_fdt` 修复，针对 `sun55iw3p1`；对 A133P 不构成直接收益。当前 2018.05 已能启动 6.6 + 显示 + ADB。

## 如果仍要实验的建议步骤

1. 在独立目录复制新仓库，保留当前 `boot_package.fex` 作为回退。
2. 以 `sun50iw10p1_v20_defconfig` 为基础，裁剪可选 U-Boot 功能（如不需要的 CMD/文件系统/显示/GUI 功能）至少 30 KB 余量，重新编译。
3. 仅替换 boot_package 中的 `u-boot.bin`，保留原厂 A133 `boot0` 和现有 `monitor.bin`、`scp.bin`、`dtb.bin`，重新打包并校验总大小 ≤ 884,736 B。
4. 只写 raw `0x1004000`（boot_package 区域，长度 `0xD8000`），不要动 `0x20000` 的 boot0。
5. 接 CH340 UART（`COM24`，115200 8N1）抓启动日志，确认 U-Boot 版本串、env 读取、kernel/DTB 加载；失败则写回原 `boot_package` 回退。

## 相关文件

- 新仓库分析副本：`/home/llj503/a527-uboot-analysis`
- 当前可用 V20 U-Boot 源码：`/home/llj503/v20-selfbuild/u-boot-2018`
- 当前可用 U-Boot 交付文件：`/home/llj503/v20-selfbuild/deliver/uboot/u-boot.bin`（SHA256 `fa917aab8bcbd334c7ac115a945d55028c4b99d868bf0915256ff303dc432d80`）
- V20 显示 bring-up 总结与 DTS 补丁见本仓库 `README.md`、`docs/v20-linux66-bringup.md`、`patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch`。

## 后续更新（2026-12-24）：已完成移植并真机通过

- **裁剪方案**：新增 `src/configs/sun50iw10p1_v20_a133_defconfig`，只关闭 V20 不用的 `CONFIG_SUNXI_NAND`、`CONFIG_SUNXI_MAC`、`CONFIG_SUNXI_NSI`、`CONFIG_AXP81X_POWER` / `CONFIG_AXP858_POWER` / `CONFIG_AXP806_POWER`、`CONFIG_CMD_SUNXI_MEMTEST`，保留 AXP2202、USB/EFEX/BURN、secure boot/verifier 等原功能。`u-boot.bin` 降到 434,400 B。
- **关键修复**：`a527-u-boot` 的 2018.07 只在 `CONFIG_OF_SEPARATE` 下调用 `use_android_image_dtb()`；V20 使用 `CONFIG_OF_BOARD=y`，导致内核拿到 U-Boot 旧 DTB 而黑屏。已补齐 `CONFIG_OF_BOARD` 分支（`common/bootm.c`）并恢复 `memset` 清旧 FDT，启动日志出现 `Using DTB from Android boot image (...)`。
- **打包**：只替换 V20 原 `boot_package` 的 `u-boot.bin`，保留原 `monitor.bin` / `scp.bin` / `dtb.bin`；`dragonsecboot -pack` 输出 753,664 B，补 0 到 884,736 B。最终 SHA256 `31a8bcca43933d9b42e12c22c3e95844381dd4573a2c3604291f0a5a10961bae`。
- **真机验证**：UART 和 ADB 均确认 `uboot_message=2018.07(12/24/2026-04:36:40)`；Linux `6.6.98+ #26`、屏幕、`/dev/dri` GPU、ADB 均正常。
- 补丁见 `patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch`、`patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch`；详情见 [v20-uboot-2018.07-a133.md](v20-uboot-2018.07-a133.md)。