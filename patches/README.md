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