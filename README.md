# A133 / Powkiddy V20 Linux Bring-up

针对 **Powkiddy V20**（全志 A133P / `sun50iw10p1` / PowerVR GE8300 / 1GB RAM）的 Linux 6.6 BSP bring-up 记录、补丁和 U-Boot 2018.07 移植记录。

## 当前状态（2026-12-24）

- 运行内核：`Linux 6.6.98+ #26 SMP PREEMPT Thu Dec 24 12:14:41 CST 2026 aarch64`（源码基线 `lcdyk0517/a527.bsp.6.6`，commit `c1c10676c75647debddcfa69bc245cfda5f983df`）。
- 引导：**U-Boot 2018.07 真机验证通过**（基于 `lcdyk0517/a527-u-boot` HEAD `b92109ec...` 编译，替换原 2018.05；`uboot_message=2018.07(12/24/2026-04:36:40)`；仅写 raw `0x1004000` 的 `boot_package`，boot0 与 p1~p5 不动）。
- 显示：RGP35_NV3051 640×480 MIPI-DSI 面板、`/dev/fb0` ARGB8888、fbcon、PWM 背光全部工作；v0.21 将 `fb_debug` 置 0，`pan_display`/`sunxi:disp:[ERR]` 刷屏清零。
- 音频：v0.19c 修复 `sunxi:Lsound-codec err 814`，内部 codec + 喇叭 PA 与耳机均有声；音量偏大时存在爆音/破音，暂按可接受保留。
- GPU：**GE8300 PowerVR 已跑通** — SDK PVR DDK BVNC `22.102.54.38`，`/dev/dri/card0`、`renderD128` 存在，`pvrsrvkm` 自动加载，4 档 GPU OPP（504/472.5/441/252 MHz @ 950 mV），`opengles_demo`（EGL 1.4 / RGBA / FSAA / shader）成功。
- 连接：UART `ttyS0` 115200、USB ADB 开机自动可用（序列号 `0123456789`，root/user 密码均为 `v20`）。
- 开机欢迎页与 `/etc/motd` 已更新，不再显示旧 `4.9.191` 文字。

## 文档

- [docs/v20-uboot-2018.07-a133.md](docs/v20-uboot-2018.07-a133.md)：U-Boot 2018.07 移植、配置裁剪、`CONFIG_OF_BOARD` DTB 修复、打包/刷入/回退与真机验证记录。
- [docs/v20-linux66-bringup.md](docs/v20-linux66-bringup.md)：V20 Linux 6.6 bring-up 总结（v0.12 → v0.21 的显示、音频、GPU、adbd、OPP 结果与遗留问题）。
- [docs/a527-uboot-analysis.md](docs/a527-uboot-analysis.md)：`lcdyk0517/a527-u-boot` 能否用于 V20/A133P 的原始可行性分析与实测结论（结论已更新为“移植完成”）。

## 内核配置（defconfig）

- [configs/sun50iw10p1_v20_defconfig](configs/sun50iw10p1_v20_defconfig)：当前真机已验证内核 **v0.21（`6.6.98+`）** 对应的内核 defconfig（由该版完整 `.config` 执行 `make savedefconfig` 生成）。已验证执行 `make ARCH=arm64 sun50iw10p1_v20_defconfig` 后与原 `.config` 的全部 `CONFIG_*` 符号差异为 **0**。
- 大小：`5,452 B`；git blob SHA-1：`f14b1325b0bce2d189ed538e69cd1cbed5caf6ad`。
- 使用方法（在 `lcdyk0517/a527.bsp.6.6` 内核源码树中，先打上 `patches/0001~0003`）：

```sh
# 将 defconfig 放入 arch/arm64/configs/
cp configs/sun50iw10p1_v20_defconfig arch/arm64/configs/
make O=out ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- sun50iw10p1_v20_defconfig
make O=out ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc) Image dtbs
```

> 注意：若 `make` 默认全量编译在 `deinterlace.ko` 等模块 `MODPOST` 阶段报未定义符号，可单独构建 `Image` 与 DTB（`KBUILD_MODPOST_WARN=1` 或 `make O=out ARCH=arm64 Image dtbs`）。defconfig 中 `CONFIG_INPUT_JOYDEV` 仍为 `n`（v0.21 状态）。

## 补丁

- [patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch](patches/0001-arm64-dts-allwinner-v20-display-v0.16.patch)：V20 DTS 从 v0.12 基线到 v0.16 的显示相关改动。
- [patches/0002-v20-linux66-gpu-support.patch](patches/0002-v20-linux66-gpu-support.patch)：GE8300 PowerVR GPU 的 Linux 6.6 / PVR DDK 适配。
- [patches/0003-v21-dts-gpu-opp-fbquiet.patch](patches/0003-v21-dts-gpu-opp-fbquiet.patch)：`fb_debug` 1→0 与 `&gpu` 四档 OPP。
- [patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch](patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch)：向 `a527-u-boot` 新增 `src/configs/sun50iw10p1_v20_a133_defconfig`。
- [patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch](patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch)：修复 `CONFIG_OF_BOARD=y` 时不从 `boot.img` 加载内嵌 DTB 的问题。

## 关键产物 SHA256

| 文件 | 大小 | SHA256 |
|---|---|---|
| U-Boot 2018.07 `u-boot.bin` | 434,400 B | `64e47f7aef4c6c071b92e98d8a6c33c1dfddf119bcfe04ef0e4dd49b56b09a8a` |
| `boot_package.fex`（U-Boot 2018.07） | 884,736 B | `31a8bcca43933d9b42e12c22c3e95844381dd4573a2c3604291f0a5a10961bae` |
| 原 2018.05 `boot_package.fex`（回退） | 884,736 B | `ceb59e5ec13efb42ced4a6242ca40defd2e6a81d32cd4fc8c8cf32c44984534d` |
| p1 boot `boot-v0.21-gpu-opp.img` | 16,252,928 B | `1af07abb785cf26b23925142a20407e64becb0c9dce941be69a9f1a02003c677` |
| 内核 Image（v0.21） | 15,304,712 B | `fce5beacbb58e8d4b350f2499546097b1fac0ea05b67323a8b8bcea99387053a` |
| DTB（v0.21） | 81,928 B | `26e9eba67d9a432b8026990aaeed877f896032ec9786179da36f5dc64abfa740` |
| `pvrsrvkm.ko`（v0.20） | 1,906,552 B | `b6e3bd9e2285e529b8fb50c9de74cb43c0bb46fee6f3b8dec4c8180c0724bc40` |
| `dc_sunxi.ko`（v0.20） | 15,616 B | `7748258b2631532483049cae46f2b2379ef8c5068eaa011f9d3834b3f0102c35` |

二进制镜像未随本仓库上传；以上校验值用于核对项目目录 `V20-linux66-bringup/` 中的交付文件。

## 待继续 / 已知非关键告警

1. `sunxi:twi-7081400.s_twi:[ERR]: pinctrl_lookup_state(sleep) failed`（不影响启动和功能）。
2. 音频大音量爆音/破音尚未做增益或功放调优。
3. 按键/开机键与 PMIC 电源管理细节、热插拔/关机流程尚未系统验收。
4. 显示早期 `pinctrl_select_state(active) for allwinner,sunxi-lcd0 fail` 与 disp2 时钟告警已不再刷屏，仍可继续整理为更干净的 DTS。
