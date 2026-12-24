# A133 / Powkiddy V20 Linux Bring-up

针对 **Powkiddy V20**（全志 A133P / `sun50iw10p1` / PowerVR GE8300 / 1GB RAM）的 Linux 6.6 BSP bring-up 记录、补丁和上游 U-Boot 分析。

## 当前状态（2026-12-24）

- 运行内核：`Linux 6.6.98+ #14 SMP PREEMPT`（源码基线 `lcdyk0517/a527.bsp.6.6`，commit `c1c10676c75647debddcfa69bc245cfda5f983df`）。
- 引导：自编译 U-Boot 2018.05（`boot_package.fex` 写入 raw `0x1004000`，原厂 A133 `boot0` 保持不动）。
- 显示：**v0.16 真机验证通过** — `/dev/fb0` 640×480 ARGB8888、fbcon、PWM 背光、RGP35_NV3051 640×480 MIPI-DSI 面板全部工作，屏幕已正常出图。
- 控制台/连接：UART `ttyS0` 115200、USB ADB（序列号 `0123456789`）、Debian trixie arm64 rootfs（p5）。
- 已更新 rootfs 中的开机欢迎页 `/usr/share/v20/boot-splash.argb` 与 `/etc/motd`，屏幕与登录提示均显示 `6.6.98+ #14`，不再显示旧 dArsOS v0.4 的 `4.9.191` 静态文字。

## 文档

- [docs/v20-linux66-bringup.md](docs/v20-linux66-bringup.md)：V20 Linux 6.6 显示 bring-up 总结（v0.12 → v0.16 的真机结果、根因、产物与遗留问题）。
- [docs/a527-uboot-analysis.md](docs/a527-uboot-analysis.md)：`lcdyk0517/a527-u-boot` 能否用于 V20/A133P 的分析与实测编译结论。

## 补丁

- [patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch](patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch)
  - V20 DTS 从 v0.12 基线到 v0.16 的显示相关改动（PMIC 稳压器、PWM 背光、disp2 fb0 参数、面板供电绑定、pinctrl 顺序、RGP35_NV3051 面板与 `lcd0` 配置）。
  - 目标文件：`arch/arm64/boot/dts/allwinner/sun50iw10p1-powkiddy-v20.dts`
  - 应用：

```bash
git apply patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch
```

## 关键产物 SHA256（v0.16）

| 文件 | SHA256 |
|---|---|
| 整卡镜像 `v20-debian-v0.16-display-20261222.img.gz` | `cf51f0e26eed4796b9696df40d6c7ca992e758cece776e824e92dd4f21674601` |
| p1 boot `boot-v0.16-display.img` | `ac48f5856795db46744c4da4d58c1a9069ac68a1422468b1deed655f8637e8ff` |
| DTB `sun50iw10p1-powkiddy-v20.dtb` | `34536a9a3cc5aae4db7baa4c55440f3a905cfc78933c4c17f38b85751718f407` |

## 待继续

1. 清理 `pinctrl_select_state(active) for allwinner,sunxi-lcd0 fail` 告警（disp 与 lcd0 共用 DSI pin group，画面已正常）。
2. 核对并修正 disp2 时钟告警：请求 `pll 150MHz / dclk 25MHz`，实际 `pll 288MHz / dclk 72MHz`。
3. 排查 SD 卡偶发 `cmd18/25` 超时（先检查卡/接触，再查 mmc 配置）。
4. 继续 PMIC、按键、音频、GE8300 PowerVR GPU 验收。