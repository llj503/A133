# Powkiddy V20 Linux 6.6 显示 Bring-up 总结（v0.12 → v0.16）

## 硬件与基线

- 设备：Powkiddy V20 / 全志 A133P / `sun50iw10p1` / PowerVR GE8300 / 1GB RAM。
- 面板：RGP35_NV3051，640×480 MIPI-DSI 4-lane，reset PD22，背光 PWM0 PD23，`lcd_bl_en` PB8。
- 内核源码：`https://github.com/lcdyk0517/a527.bsp.6.6`，基线 commit `c1c10676c75647debddcfa69bc245cfda5f983df`，版本 `6.6.98+`。
- 引导：自编译 U-Boot 2018.05；保留原厂 A133 `boot0`（raw `0x20000`）和原厂 `monitor.bin`/`scp.bin`/`dtb.bin`，只替换 `boot_package.fex` 中的 U-Boot（raw `0x1004000`，包大小 884,736 B）。
- 分区：p1 offset 扇区 41,984（byte 21,495,808），大小 31,744 扇区（16,252,928 B）；p5 为 Debian trixie arm64 rootfs。

## 版本进展

| 版本 | 关键改动 | 真机结果 |
|---|---|---|
| v0.12 | U-Boot 读取 boot 内嵌 DTB、CCU/WakeupGen 修复、UART0 console、USB `usbc0` DEVICE 模式、CONFIG_NET 使 ADB 可用、rootfs 密码配置 | 已验证基线：Debian + UART + ADB root |
| v0.13 | 移植 4.9 `rgp35_nv3051.c` 到 6.6；适配 disp2 API、补 dma-heap helper、补 `dsi_turn_on_peripheral_command()`、PWM probe `devm_of_platform_populate()`、DTS 增加 disp/lcd0/pmu | PWM probe 失败，disp deferred；`/dev/fb0` 不存在；`/dev/disp` 存在 |
| v0.14 | 在 `&{/aliases}` 把 `pwm0` alias 指向 parent `&pwm`，修复 `of_alias_get_id("pwm")` | PWM probe 成功，`RGP35 LCD` attach，ADB 可用；但 `/dev/fb0` 仍不存在，`lcd_gpio_0` 和 disp regulator 告警 |
| v0.15 | `&disp` 增加 `fb_num/fb_format/fb0_map/fb0_width/fb0_height`、AXP2202 supply phandle；`&disp` 加 `pinctrl-0=<&pwm0_pins_a>` 以推迟 probe | `/dev/fb0` 创建成功、fbcon 注册成功、告警消失；但 **PD23 被 disp 抢占**，`pwm0` pinctrl active 失败，背光 PWM 未使能 → 黑屏 |
| v0.16 | `&disp` 的 `pinctrl-0` 改为 `<&dsi4lane_pins_a>` | **显示成功**：fb0 + fbcon + 面板 + 背光全部出图；已更新开机欢迎页和 `/etc/motd` 显示 6.6 内核 |

## 三个关键根因

### 1. `fb_top.c` 需要 `&disp` 上的 framebuffer 参数（v0.15）

6.6 的 `bsp/drivers/video/sunxi/disp2/disp/fb_top.c` 编译进内核（旧的 `dev_fb.c` 不参与编译）。`fb_init()` → `sunxi_get_fb_config()` 从 `&disp` 设备节点读取：

- `fb_num`（缺失时返回 0 → `sunxi_get_fb_config()` 返回 -1 → `fb_core_init()` 不执行，因此没有 `/dev/fb0`）
- `fb_format`、`fb_debug`
- `fb0_map`：4 项数组 `<display channel layer zorder>`
- `fb0_width` / `fb0_height`

v0.15 增加：

```dts
fb_num = <1>;
fb_format = <0>;          /* ARGB8888 */
fb_debug = <1>;
fb0_map = <0 1 0 16>;     /* display0, UI channel1, layer0, zorder16 */
fb0_width = <640>;
fb0_height = <480>;
```

### 2. 面板供电与 GPIO 解析（v0.15）

- `lcd_regulator_get_wrap()` 按 4.9 DTS 的字符串 `axp2202-cldo1` / `bldo3` / `bldo1` / `aldo2` 调用 `regulator_get(dev, name)`；6.6 regulator 框架要求 consumer 节点 `&disp` 上有 `<name>-supply` 属性，否则使用 dummy regulator。
- disp 原来在 0.699s 就 probe，而 `300b000.pinctrl` 到 1.2s 才 probe；`of_get_named_gpio()` 返回 `-EPROBE_DEFER` 后被 `disp_sys_script_get_item()` 当作普通无效值丢弃，导致 `lcd_gpio_0`（PD22 reset）、`lcd_gpio_1`（PE0）、`lcd_bl_en`（PB8）全部无效。
- v0.15 给 AXP2202 regulator 节点加 label 并在 `&disp` 绑定四个 `axp2202-*-supply`；同时通过 `&disp` 的 `pinctrl-0` 建立对 pio 的 probe 顺序依赖。

### 3. `pinctrl-0` 不能抢占 PD23（v0.16）

v0.15 最初给 `&disp` 使用：

```dts
pinctrl-0 = <&pwm0_pins_a>;
```

结果 `disp` 先占用了 PD23，PWM0 子设备再申请 active pinctrl 时报错：

```text
sun50iw10p1-pinctrl 300b000.pinctrl: pin PD23 already requested by 6000000.disp; cannot claim for 300a010.pwm0
platform 300a010.pwm0: Error applying setting, reverse things back
sunxi:pwm-300a010.pwm0:[ERR]: pinctrl_select_state(active) failed
sunxi:pwm-300a000.pwm:[ERR]: enable pwm chan 0 failed
```

v0.16 改为：

```dts
pinctrl-names = "default";
pinctrl-0 = <&dsi4lane_pins_a>;
```

`dsi4lane_pins_a` 本来就是显示控制器使用的 DSI pin group，既保留对 pio 的 probe 依赖，又不占用 PD23；`pwm0` 可正常申请 PD23 并使能背光。

## 屏幕文字“Kernel 4.9.191”来源

屏幕出的第一张图来自 `/etc/init.d/v20display`：开机时把 `/usr/share/v20/boot-splash.argb` 直接写入 `/dev/fb0`。原图是 dArsOS v0.4 的静态 ARGB 图，里面写死了 `Kernel 4.9.191 (dArsOS V20 self-built)`；`/etc/motd` 也保留旧文字。实际运行内核由 `uname -a` 确认是：

```text
Linux v20-debian 6.6.98+ #14 SMP PREEMPT Tue Dec 22 14:46:29 CST 2026 aarch64 GNU/Linux
```

`/lib/modules/4.9.191` 只是 p5 rootfs 中遗留的旧 KNULLI 模块目录，不代表当前内核。已替换：

- `/usr/share/v20/boot-splash.argb` → 640×480 新 6.6 欢迎页（MD5 `cf4b4c08e619cf9078a618a07cb9348c`），并直接写入 `/dev/fb0` 生效；
- `/etc/motd` → `Kernel: 6.6.98+ #14 (dArsOS V20 self-built)`。

## v0.16 交付物与校验

- 内核 Image：14,223,368 B，SHA256 `1c279420e4f0b64e10dec90c5e79cda079398355215f58b7c14131ce66e40192`（v0.13～v0.16 相同）。
- DTB：79,536 B，SHA256 `34536a9a3cc5aae4db7baa4c55440f3a905cfc78933c4c17f38b85751718f407`。
- p1 boot：`boot-v0.16-display.img`，16,252,928 B，SHA256 `ac48f5856795db46744c4da4d58c1a9069ac68a1422468b1deed655f8637e8ff`。
- raw 整卡：`v16-66-dtb.img`，4,400,890,368 B，SHA256 `e43394bdabe181fd9c783d1772be2e9137dd323268ad0aae8ef5479447444235`。
- 整卡镜像：`v20-debian-v0.16-display-20261222.img.gz`，148,959,165 B，SHA256 `cf51f0e26eed4796b9696df40d6c7ca992e758cece776e824e92dd4f21674601`。

已离线验证 DTB 属性、boot 内嵌 kernel/ramdisk/DTB、raw p1 回读 SHA256 与 `gzip -t`；v0.16 已真机烧录并确认显示输出。

## 当前遗留问题与下一步

1. `pinctrl_select_state(active) for allwinner,sunxi-lcd0 fail`：dsi pin group 被 disp 占用后 lcd0 再申请失败；画面已正常，后续可清理为单处申请。
2. 时钟告警：`lcd 0, clk: pll(150000000),clk(150000000),dclk(25000000)`，`clk real:pll(288000000),clk(288000000),dclk(72000000)`；需核对 CCU PLL 下限/面板 DSI 时序。
3. SD 卡约启动 30s 后出现大量 `sunxi_mmc_host-4020000.sdmmc` `cmd18/25` 超时，影响 rootfs 读取和 ADB 命令；先检查 TF 卡/接触，再排查 mmc 配置。
4. PMIC 电源管理、开机键/按键、音频、GE8300 PowerVR GPU 尚未验收。

## 回退

- v0.12 基线整卡：`v20-debian-v0.12-net-adb-20261222.img.gz`（SHA256 `81bc8d01948a5f75f70ac6622f44293bb16975a589fb87a444543d1533b716a5`）。
- 仅回退 p1：刷回 `boot-v0.14-display.img` 或 v0.12 boot 镜像。

## 后续进展（v0.17～v0.21，2026-12-24 真机验证）

- **音频（v0.19c）**：修复 `sunxi:Lsound-codec err 814`；内部 codec + 喇叭 PA 验证可出声，耳机也有声；音量偏大时存在爆音/破音，暂按可接受保留。回退包见 `V20-linux66-bringup/linux66-v19c-audio-20261224/`。
- **GE8300 PowerVR GPU（v0.20）**：使用 SDK 自带 PVR DDK（BVNC `22.102.54.38`）编译 `pvrsrvkm.ko` / `dc_sunxi.ko`，适配 6.6 API；内核侧补 `gpu_domain` reset 容错、`pvrmod`/debugfs 空指针保护、`CacheOpInit2` 失败回退、`vmap` 参数等。真机 `opengles_demo` 输出 EGL 1.4（Imagination）、RGBA/FSAA 与 shader 全部成功，无内核 oops。
  - 内核支持补丁：`patches/0002-v20-linux66-gpu-support.patch`
  - 最终模块 SHA256：`pvrsrvkm.ko` `b6e3bd9e...`、`dc_sunxi.ko` `7748258b...`
  - 开机自动加载：`/etc/modules-load.d/v20-gpu.conf`（`pvrsrvkm`、`dc_sunxi`），`/lib/modules/6.6.98+/extra/`
- **adbd 开机异常**：根因是旧 `/etc/init.d/usbadb` 在 FunctionFS descriptors 尚未就绪时绑定 UDC，`ffs_do_functionfs_bind()` 返回 `-ENODEV`，残留 adbd 占用 `tcp:5037`。新脚本等待 UDC/ep1/200ms 并重试 3 次，开机后 ADB 自动可用（备份 `/etc/init.d/usbadb.bak.v1`）。
- **v0.21 DTS GPU OPP 与显示日志清理**：`&disp` 的 `fb_debug` 从 1 改为 0（`pan_display ret 12/13` 是成功时剩余 jiffies，`fb_debug=1` 走 `KERN_ERR` 刷屏）；新增 `&gpu` 节点（`pll_rate=504000`、4 档 OPP `504/472.5/441/252 MHz @ 950 mV`、`gpu_idle=0`、`dvfs_status=1`）。补丁：`patches/0003-v21-dts-gpu-opp-fbquiet.patch`。
- **v0.21 真机状态**：
  - 内核：`Linux v20-debian 6.6.98+ #26 SMP PREEMPT Thu Dec 24 12:14:41 CST 2026 aarch64`
  - GPU：`pvrsrvkm 1800000.gpu` 读到 4 档 OPP，`core 504000000`，`[drm] Initialized pvr ... on minor 0`；`/dev/dri/card0`、`renderD128`
  - 显示日志：`pan_display|sunxi:disp:[ERR]` 计数为 0
  - p1 boot：`boot-v0.21-gpu-opp.img`，16,252,928 B，SHA256 `1af07abb785cf26b23925142a20407e64becb0c9dce941be69a9f1a02003c677`
  - 内核 Image：15,304,712 B，SHA256 `fce5beacbb58e8d4b350f2499546097b1fac0ea05b67323a8b8bcea99387053a`；DTB：81,928 B，SHA256 `26e9eba67d9a432b8026990aaeed877f896032ec9786179da36f5dc64abfa740`
- **U-Boot 2018.07**：2026-12-24 已从 2018.05 切换到基于 `lcdyk0517/a527-u-boot` 编译的 2018.07，真机验证通过；详见 [v20-uboot-2018.07-a133.md](v20-uboot-2018.07-a133.md) 与 `patches/0004~0005`。
- **剩余非关键告警**：`sunxi:twi-7081400.s_twi:[ERR]: pinctrl_lookup_state(sleep) failed`，不影响启动与功能。