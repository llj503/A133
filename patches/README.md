# Patches

本目录只保留经过验证、可在对应上游干净提交上直接应用的补丁。早期基于未入库 v0.12/v0.20 增量 DTS 的 3 个旧内核补丁已删除。

## 一、内核补丁（Linux 6.6 v0.22 完整系列）

- 位置：`kernel-v0.22/0001-dts-makefile.patch` ～ `kernel-v0.22/0005-gpu-pvrsrvkm-dc-sunxi.patch`
- 目标基线：`https://github.com/lcdyk0517/a527.bsp.6.6` commit `c1c10676c75647debddcfa69bc245cfda5f983df`
- 说明：板级 DTS 本体唯一存放在仓库 `dts/sun50iw10p1-powkiddy-v20.dts`，两个 SoC `.dtsi` 从上游 `bsp/configs/linux-5.15/` 原样复制。
- **推荐一键复现（自动拷 `.dtsi` 和正本 `.dts` + `git apply` 全部 5 个补丁 + defconfig + autogen 头 + 编译并强校验 DTB SHA256）**：

```bash
bash /path/to/A133/scripts/apply_v20_kernel.sh /path/to/a527.bsp.6.6 "$HOME/v20-linux66-out"
# 同时编译内核 Image：
bash /path/to/A133/scripts/apply_v20_kernel.sh /path/to/a527.bsp.6.6 "$HOME/v20-linux66-out" --build-image
```

详细内容表与复现哈希见根目录 [../README.md](../README.md)。

## 二、U-Boot 2018.07 补丁（真机验证通过）

### `0004-uboot-2018.07-add-v20-a133-defconfig.patch`

- 作用：向 `lcdyk0517/a527-u-boot` 仓库新增 `src/configs/sun50iw10p1_v20_a133_defconfig`。
- 内容：关闭 NAND、MAC、NSI、AXP81x/858/806、memtest；保留 AXP2202、USB/EFEX/BURN、secure boot 等。编译得到 434,400 B `u-boot.bin`。

### `0005-uboot-2018.07-bootm-android-dtb-of-board.patch`

- 作用：修改 `src/common/bootm.c`，在 `CONFIG_OF_BOARD=y` 时也调用 `use_android_image_dtb()`，从 `boot.img` 内嵌 DTB 复制给内核，并清空旧 FDT 残留。
- 验证：v2 真机启动日志出现 `Using DTB from Android boot image (...)`，屏幕、MMC/rootfs、GPU、ADB 均正常。

### U-Boot 应用方式

目标基线：`https://github.com/lcdyk0517/a527-u-boot` commit `b92109ec1e32c62107da94dde7b788808a4ff5e1`（U-Boot 2018.07），两者均已实测 `git apply --check` 与 `git apply` 通过：

```bash
cd /path/to/a527-u-boot
git apply /path/to/A133/patches/0004-uboot-2018.07-add-v20-a133-defconfig.patch
git apply /path/to/A133/patches/0005-uboot-2018.07-bootm-android-dtb-of-board.patch
```
