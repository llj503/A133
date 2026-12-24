# Patches

## `0001-arm64-dts-allwinner-v20-display-v0.16.patch`

- 作用：对 `lcdyk0517/a527.bsp.6.6` 中
  `arch/arm64/boot/dts/allwinner/sun50iw10p1-powkiddy-v20.dts`
  应用 v0.13～v0.16 的显示链路改动。
- 基线：v0.12 最小 DTS（仅 UART0 + SDC0）。
- 包含内容：
  - AXP2202 PMIC 稳压器节点及 `&disp` 的 `axp2202-*-supply` 绑定；
  - PWM0（PD23，50 kHz）背光，`&{/aliases}` 中 `pwm0 = &pwm`；
  - `&disp` 的 `fb_num/fb_format/fb_debug/fb0_map/fb0_width/fb0_height`；
  - `&disp` 的 disp2 初始化参数与 `<&dsi4lane_pins_a>` probe 顺序依赖（避免抢占 PD23）；
  - RGP35_NV3051 640×480 MIPI-DSI 面板节点与 `&lcd0` 配置。
- 应用方式（在内核源码根目录执行）：

```bash
git apply /path/to/0001-arm64-dts-allwinner-v20-display-v0.16.patch
```

或使用 `patch -p1 < ...`。

验证：在 v0.12 DTS 基线上 `git apply --check` 通过；应用后与 v0.16 真机验证的 DTS 完全一致。

注意：v0.13 还涉及面板驱动 `rgp35_nv3051.c`、disp2/PWM API 适配和 dma-heap 等内核源码改动，本补丁**只包含设备树**；完整镜像/构建脚本见项目目录 `V20-linux66-bringup/linux66-v16-backlight-20261222`。

## `0002-v20-linux66-gpu-support.patch`

- 作用：V20 在 Linux 6.6.98 上启用 GE8300 PowerVR GPU 所需的内核/DDK 适配（`bsp/drivers/pm_domain/gpu_domain.c`、`img-rgx` 内核模块等）。
- 基线：`lcdyk0517/a527.bsp.6.6` + V20 显示/音频补丁。
- 应用方式（内核源码根目录）：`git apply /path/to/0002-v20-linux66-gpu-support.patch`。
- 验证：v0.20/v0.21 真机 `opengles_demo` 通过。

## `0003-v21-dts-gpu-opp-fbquiet.patch`

- 作用：修改 `arch/arm64/boot/dts/allwinner/sun50iw10p1-powkiddy-v20.dts`：`&disp` 的 `fb_debug` 1→0，消除 `pan_display` 刷屏；新增 `&gpu` 节点（504/472.5/441/252 MHz 四档 OPP，950 mV）。
- 应用方式（内核源码根目录）：`git apply /path/to/0003-v21-dts-gpu-opp-fbquiet.patch`。
- 验证：v0.21 真机解析到 4 档 OPP，显示错误日志计数为 0。

## `0004-uboot-2018.07-add-v20-a133-defconfig.patch`

- 作用：向 `lcdyk0517/a527-u-boot` 仓库（HEAD `b92109ec...`）新增 `src/configs/sun50iw10p1_v20_a133_defconfig`。
- 基线：V20 原有 `sun50iw10p1_v20_defconfig`。
- 内容：关闭 NAND、MAC、NSI、AXP81x/858/806、memtest；保留 AXP2202、USB/EFEX/BURN、secure boot 等。编译得到 434,400 B `u-boot.bin`。
- 应用方式（a527-u-boot 仓库根目录）：`git apply /path/to/0004-uboot-2018.07-add-v20-a133-defconfig.patch`。

## `0005-uboot-2018.07-bootm-android-dtb-of-board.patch`

- 作用：修改 `src/common/bootm.c`，在 `CONFIG_OF_BOARD=y` 时也调用 `use_android_image_dtb()`，从 `boot.img` 内嵌 DTB 复制给内核，并清空旧 FDT 残留。
- 应用方式（a527-u-boot 仓库根目录）：`git apply /path/to/0005-uboot-2018.07-bootm-android-dtb-of-board.patch`。
- 验证：v2 真机启动日志出现 `Using DTB from Android boot image (...)`，屏幕、MMC/rootfs、GPU、ADB 均正常。