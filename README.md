# A133 / Powkiddy V20 Linux Bring-up

针对 **Powkiddy V20**（全志 A133P / `sun50iw10p1` / PowerVR GE8300 / 1GB RAM）的 Linux 6.6 BSP bring-up 记录、**可从干净上游完整复现的内核/U-Boot 补丁**以及 U-Boot 2018.07 移植记录。

## 当前状态（2026-12-24）

- 运行内核：`Linux 6.6.98+ #27 SMP PREEMPT Thu Dec 24 15:23:42 CST 2026 aarch64`（即 bring-up v0.22；源码基线 `https://github.com/lcdyk0517/a527.bsp.6.6`，commit `c1c10676c75647debddcfa69bc245cfda5f983df`）。
- 引导：**U-Boot 2018.07 真机验证通过**（基于 `lcdyk0517/a527-u-boot` HEAD `b92109ec1e32c62107da94dde7b788808a4ff5e1` 编译，替换原 2018.05；仅写 raw `0x1004000` 的 `boot_package`，`boot0` 与 p1~p5 不动）。
  - 注意：`boot0`、`boot_package.cfg`、`monitor.bin`、`scp.bin`、`dtb.bin` **均来自 KNULLI**（不是 A133 官方原厂 blob），只有 `u-boot.bin` 是自编译。详见 [docs/boot-blobs-provenance.md](docs/boot-blobs-provenance.md)。
- 显示：RGP35_NV3051 640×480 MIPI-DSI 面板、`/dev/fb0` ARGB8888、fbcon、PWM 背光全部工作；`fb_debug` 置 0，`pan_display`/`sunxi:disp:[ERR]` 刷屏清零。
- 音频：内部 codec + 喇叭 PA 与耳机均有声（修复 `sunxi:Lsound-codec err 814`）；大音量存在爆音/破音，暂保留。
- GPU：**GE8300 PowerVR 已跑通** — SDK PVR DDK BVNC `22.102.54.38`，`/dev/dri/card0`、`renderD128` 存在，`pvrsrvkm` 与 `dc_sunxi` 开机自动加载，4 档 GPU OPP（504/472.5/441/252 MHz @ 950 mV），`opengles_demo` 成功，fb0 抓图确认渲染画面。
- 输入与 ES 进展：v0.22 开启 `CONFIG_INPUT_JOYDEV=y` 以支持 EmulationStation 手柄输入；DTS 将电源键/功能键整理为独立按键节点。Batocera EmulationStation 交叉编译版已在 V20 fb0 真机出图（冒烟运行通过）。
- 连接：UART `ttyS0` 115200、USB ADB 开机自动可用（序列号 `0123456789`，root/user 密码均为 `v20`）。

## 文档

- [docs/v20-uboot-2018.07-a133.md](docs/v20-uboot-2018.07-a133.md)：U-Boot 2018.07 移植、配置裁剪、`CONFIG_OF_BOARD` DTB 修复、打包/刷入/回退与真机验证记录。
- [docs/boot-blobs-provenance.md](docs/boot-blobs-provenance.md)：**`boot0`、`boot_package.cfg`、`monitor.bin`、`scp.bin`、`dtb.bin` 的 KNULLI 真实来源、完整 SHA256 与一键下载/解包核对脚本**。
- [docs/v20-linux66-bringup.md](docs/v20-linux66-bringup.md)：V20 Linux 6.6 bring-up 总结（v0.12 → v0.21/v0.22 显示、音频、GPU、adbd、OPP 结果与遗留问题）。
- [docs/a527-uboot-analysis.md](docs/a527-uboot-analysis.md)：`lcdyk0517/a527-u-boot` 能否用于 V20/A133P 的可行性分析与实测结论。

## 内核完整补丁（v0.22，可在干净上游树上复现）

早期根目录下的 `patches/0001`、`0002`、`0003` 是针对未提交进上游的 v0.12/v0.20 基线 DTS 增量文本补丁（上游根本没有 `sun50iw10p1-powkiddy-v20.dts`），在干净克隆上无法应用，**已删除并替换为以下完整、互不重叠的补丁系列**（位于 `patches/kernel-v0.22/`）：

| 文件 | 内容 | 涉及文件数 |
|---|---|---|
| [0001-dts-makefile.patch](patches/kernel-v0.22/0001-dts-makefile.patch) | 仅修改 DTS `Makefile`，新增 `dtb-$(CONFIG_ARCH_SUN50IW10)` 编译项（DTS 本体由脚本从 `dts/sun50iw10p1-powkiddy-v20.dts` 单一正本拷入，避免双份内容不一致） | 1 |
| [0002-display-drivers.patch](patches/kernel-v0.22/0002-display-drivers.patch) | disp2 驱动/Kconfig/Makefile 编译适配、`panels/rgp35_nv3051.c` 面板驱动、Kconfig 符号修正、`fbmem.c` 导出 `get_fb_info`/`put_fb_info`（GPU/显示栈符号需求） | 11 |
| [0003-pm-pwm-audio.patch](patches/kernel-v0.22/0003-pm-pwm-audio.patch) | `gpu_domain.c`（GPU 电源域）、`pwm-sunxi.c`（背光 PWM）、`snd_sun50iw10_codec.c`（内部 codec 音频寄存器/通路） | 3 |
| [0004-input-dma-mm.patch](patches/kernel-v0.22/0004-input-dma-mm.patch) | `rocknix-joypad.c` 手柄驱动适配、`dma-heap.c`/`dma-heap.h`（DE/显示 CMA 分配）、`pgtable-generic.c` 导出 `__pte_offset_map` | 4 |
| [0005-gpu-pvrsrvkm-dc-sunxi.patch](patches/kernel-v0.22/0005-gpu-pvrsrvkm-dc-sunxi.patch) | `bsp/modules/gpu` 下 PVR DDK（BVNC `22.102.54.38`）与 `dc_sunxi` 的 Linux 6.6 编译修复、10 个驱动跟踪文件改动 + 3 个 `rogue_km/include/std*.h` 极简头文件 shim（供内核空间构建使用） | 13 |

### 补丁之外由脚本自动补齐的文件（均不需二进制上传）

1. **`sun50iw10p1.dtsi` 与 `sun50iw10p1-clk.dtsi`**：直接从同一上游内核树已跟踪文件原样复制（上游目录为 `bsp/configs/linux-5.15/`，字节完全一致），避免在补丁里重复内嵌 106 KB 的 `.dtsi`；所需 `dt-bindings` 头文件上游已自带。`CONFIG_ARCH_SUN50IW10` / `CONFIG_ARCH_SUN50IW10P1` 在上游 `bsp/platform/Kconfig` 中已定义。
2. **`bsp/include/sunxi-autogen.h`**：顶层 `Makefile` 的 `LINUXINCLUDE` 含 `-I$(srctree)/bsp/include`（如 `ccu_common.c` 包含 `<sunxi-autogen.h>`），该文件是 BSP 构建期生成头（被 `.gitignore` 忽略），脚本会自动写入最小定义（`AW_BSP_VERSION`）。
3. **[configs/sun50iw10p1_v20_defconfig](configs/sun50iw10p1_v20_defconfig)**：对应真机 **v0.22** 完整配置（含 `CONFIG_LCD_SUPPORT_RGP35_NV3051=y`、`CONFIG_INPUT_JOYDEV=y`）。
   - 回环验证：`make ARCH=arm64 sun50iw10p1_v20_defconfig` 展开后的全部 `CONFIG_*` 与真机 v0.22 `.config` **差异为 0**（与 v0.21 基线 `.config.bak-v021` 相比仅多出 `CONFIG_INPUT_JOYDEV=y`）。
4. **[dts/sun50iw10p1-powkiddy-v20.dts](dts/sun50iw10p1-powkiddy-v20.dts)**：完整板级 DTS **唯一正本**（12,981 字节，包含显示/背光/PMIC/按键/GPU OPP/音频等全部最终改动），脚本直接把它拷入内核树。

### 一键复现（推荐）

```bash
git clone https://github.com/lcdyk0517/a527.bsp.6.6.git
cd a527.bsp.6.6
git checkout c1c10676c75647debddcfa69bc245cfda5f983df

# 克隆本仓库后运行脚本（自动复制两个 .dtsi 和正本 .dts + git apply 0001~0005 + defconfig + autogen 头 + 编译并 sha256 强校验 DTB）
bash /path/to/A133/scripts/apply_v20_kernel.sh "$PWD" "$HOME/v20-linux66-out"

# 如需同时编译内核 Image（加 --build-image；脚本已处理 ARCH=arm64 与 KBUILD_MODPOST_WARN=1）：
bash /path/to/A133/scripts/apply_v20_kernel.sh "$PWD" "$HOME/v20-linux66-out" --build-image
```

### 干净树实测复现校验值（2026-12-24 在全新 `git worktree` 上验证通过）

- `git apply --check`：`0001` ~ `0005` 全部干净应用成功，5 个补丁文件路径**零重叠**。
- 展开 `.config` md5：`4a9b7ac4d681c16cc4a5414c3dcf5c08`（与真机 v0.22 配置一致）。
- DTB `sun50iw10p1-powkiddy-v20.dtb`：大小 **81,928 B**，SHA256 **`8f09fb5f76d97a19b0b13416d3f40ce4ae45656953c73f7036b1cc803f7987c2`**（与真机原版逐字节一致）。
- `Image` 编译（`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- KBUILD_MODPOST_WARN=1 -j$(nproc) Image`）退出码 0，大小 **15,306,760 B**（与真机 v0.22 原版完全一致）；对 `vmlinux` 全部已定义符号的名称与大小做 `nm -S` 对比，**除 `linux_banner`（编译时间字符串长度差 1 字节）外零差异**；10 个修改过的驱动 `.o` 的 `.text` 段哈希与原版一致。
- 说明：直接不带 `KBUILD_MODPOST_WARN=1` 全量 `make` 会在与本机无关的 `bsp/drivers/di/deinterlace.ko` 模块 `MODPOST` 阶段报 `di_dev_reset` 未定义，加 `KBUILD_MODPOST_WARN=1` 仅构建 `Image` 即可规避。

## U-Boot 补丁（保留原编号，已验证干净树 `git apply` 通过）

- [patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch](patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch)：向 `a527-u-boot` 新增 `src/configs/sun50iw10p1_v20_a133_defconfig`（新文件补丁，无基线依赖）。
- [patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch](patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch)：修复 `CONFIG_OF_BOARD=y` 时不从 `boot.img` 加载内嵌 DTB 的问题。
- 目标基线：`https://github.com/lcdyk0517/a527-u-boot` commit `b92109ec1e32c62107da94dde7b788808a4ff5e1`（U-Boot 2018.07），两者均已实测 `git apply --check` 与 `git apply` 通过。

## 关键产物 SHA256

| 文件 | 大小 | SHA256 |
|---|---|---|
| U-Boot 2018.07 `u-boot.bin`（自编译） | 434,400 B | `64e47f7aef4c6c071b92e98d8a6c33c1dfddf119bcfe04ef0e4dd49b56b09a8a` |
| `boot_package.fex`（U-Boot 2018.07） | 884,736 B | `31a8bcca43933d9b42e12c22c3e95844381dd4573a2c3604291f0a5a10961bae` |
| 原 2018.05 `boot_package.fex`（回退用） | 884,736 B | `ceb59e5ec13efb42ced4a6242ca40defd2e6a81d32cd4fc8c8cf32c44984534d` |
| KNULLI `boot0.img`（非本仓库生成，用于核对来源） | 65,536 B | `638d5d75f9d348a4fbcadb901a2c102fd88148900c3d186acc7ae6d4095784c4` |
| 内核 `Image`（v0.22，大小一致；时间戳字段随编译时间变化） | 15,306,760 B | 真机原版（#27）以大小与 `vmlinux` 符号表比对验证 |
| 内核 DTB `sun50iw10p1-powkiddy-v20.dtb`（v0.22） | 81,928 B | `8f09fb5f76d97a19b0b13416d3f40ce4ae45656953c73f7036b1cc803f7987c2` |
| `pvrsrvkm.ko` | 1,906,552 B | `b6e3bd9e2285e529b8fb50c9de74cb43c0bb46fee6f3b8dec4c8180c0724bc40` |
| `dc_sunxi.ko` | 15,616 B | `7748258b2631532483049cae46f2b2379ef8c5068eaa011f9d3834b3f0102c35` |

二进制镜像未随本仓库上传；以上校验值用于核对项目目录 `V20-linux66-bringup/` 中的交付文件。内核补丁源码仅含源码改动，PVRSRVKM 底层固件/用户态库仍优先使用 SDK 自带的 GE8300 PowerVR 栈。

## 待继续 / 已知非关键告警

1. `sunxi:twi-7081400.s_twi:[ERR]: pinctrl_lookup_state(sleep) failed`（不影响启动和功能）。
2. 音频大音量爆音/破音尚未做增益或功放调优。
3. EmulationStation 手柄按键序号与 `es_input.cfg` 映射收尾（当前拆机状态 L1/R1/L2/R2 不便按，本机无实体 Mode 键，需采用非阻塞映射配置）。
4. 按键/PMIC 关机流程与续航细节尚未系统验收。
