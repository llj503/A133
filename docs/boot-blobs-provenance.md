# V20 引导二进制（boot0 / boot_package 组件）真实来源与 SHA256

本文精确记录 V20 当前引导链中各非自编译二进制 blob 的来源，纠正早期文档中笼统写“原厂 boot0”的含糊说法。

**结论先说**：`boot0`、`boot_package.cfg`、`monitor.bin`、`scp.bin`、`dtb.bin` **全部直接来自 KNULLI**（`knulli-linux` 仓库预置文件与 KNULLI 预编译 `boot_package.fex`），**不是** A133 官方 Tina SDK 原厂的引导 blob。只有 `u-boot.bin` 是我们用源码自行编译的。

**仓库约定不上传二进制 blob**；以下给出精确上游 URL、commit 锚点、SHA256 和一键下载/解包核对脚本，可自行逐字节复现。

## 1. 逐项来源与 SHA256 对照表（已实测核对）

| 组件 | 位置 / 大小 | 真实来源 | SHA256 |
|---|---|---|---|
| `boot0.img`（`boot0`） | TF 卡 raw `0x20000`（65,536 B） | **KNULLI**：`knulli-cfw/knulli-linux` 分支 `knulli-main` 的 `package/boot/uboot-a133/powkiddy-v20/boot0.img`（与下方 `knulli-distribution` 的 `partitions/boot0.img` 字节一致） | `638d5d75f9d348a4fbcadb901a2c102fd88148900c3d186acc7ae6d4095784c4` |
| `boot_package.cfg` | 打包配置（166 B） | **KNULLI**：`knulli-cfw/knulli-linux` 分支 `knulli-main` 的 `package/boot/uboot-a133/powkiddy-v20/boot_package/boot_package.cfg` | `7da78360a3ad56042cf4f4c76c87bbd73f0466fdb58fda7f3e4b9c253c32b017` |
| `monitor.bin` | `boot_package.fex` 中 `monitor` 块 | **KNULLI**：从 `knulli-distribution` 预编译 `boot_package.fex` 用官方 `extract_boot_package.py` 解包；与 `knulli-linux` 仓库 `boot_package/monitor.bin` 哈希一致 | `6641103d93eb7aa45e57b67e3923c2dc098794e974187cb4b295505fca5bd9c9` |
| `scp.bin` | `boot_package.fex` 中 `scp` 块 | **KNULLI**：同上，从 `boot_package.fex` 解包；与 `knulli-linux` 仓库 `boot_package/scp.bin` 哈希一致 | `2b997e567cbb240e06285e0b95e915c64cd0f95bb47127d73fac85be286239f2` |
| `dtb.bin` | `boot_package.fex` 中 `dtb` 块（153,088 B，含块对齐填充） | **KNULLI**：从 `knulli-distribution` 预编译 `partitions/boot_package.fex` 解包出的 `dtb.bin` | `e560a7d06dc34f877bd696ac5e177ce9d3e3f57db39aa5a63c7ce72a79b247ec` |
| `u-boot.bin` | `boot_package.fex` 中 `u-boot` 块（434,400 B） | **我们自编译，非 KNULLI**：`lcdyk0517/a527-u-boot`（`b92109ec`）+ `patches/0004`、`0005` 补丁 | `64e47f7aef4c6c071b92e98d8a6c33c1dfddf119bcfe04ef0e4dd49b56b09a8a` |

### 来源锚点与已验证链接

- **`knulli-cfw/knulli-linux`**（分支 `knulli-main`）：
  - `boot0.img` raw 下载：
    `https://raw.githubusercontent.com/knulli-cfw/knulli-linux/knulli-main/package/boot/uboot-a133/powkiddy-v20/boot0.img`
  - `boot_package/` 目录下的 `boot_package.cfg`、`monitor.bin`、`scp.bin`、`powkiddy-v20.dts`：
    `https://raw.githubusercontent.com/knulli-cfw/knulli-linux/knulli-main/package/boot/uboot-a133/powkiddy-v20/boot_package/<文件名>`
  - 解包脚本 `extract_boot_package.py`：
    `https://raw.githubusercontent.com/knulli-cfw/knulli-linux/knulli-main/package/boot/uboot-a133/extract_boot_package.py`
- **`knulli-cfw/distribution`**（commit `ab3a6809286b3cff1648fb8c96a0200bc869beb6`，已实测 HTTP 200 可直接下载，非 LFS 指针）：
  - `boot_package.fex`（4,702,208 B，SHA256 `9138e92d06a77a2844fb101ec2b2fa15ef11770a901b917ccafd82275b35114e`）：
    `https://raw.githubusercontent.com/knulli-cfw/distribution/ab3a6809286b3cff1648fb8c96a0200bc869beb6/board/batocera/allwinner/a133/powkiddy-v20/partitions/boot_package.fex`
  - `partitions/boot0.img`（与上述 `boot0.img` 相同）。

### 真机实测核对

在 V20 运行系统中对启动 TF 卡块设备（`/dev/mmcblk0`，SD16G）偏移 `0x20000` 处读取 65,536 字节（`dd if=/dev/mmcblk0 bs=65536 skip=2 count=1`），SHA256 为 `638d5d75f9d348a4fbcadb901a2c102fd88148900c3d186acc7ae6d4095784c4`，与 KNULLI `boot0.img` 完全一致。

## 2. 两个容易混淆的说明

1. **内核 DTB 不是 `boot_package` 里的 `dtb.bin`**：
   - `boot_package` 里的 `dtb.bin` 是引导包中的 `dtb` 项（来自 KNULLI）。KNULLI `package/boot/uboot-a133/uboot-a133.mk` 第 26–28 行显示官方构建时用 `dtc -I dts -O dtb` 编译 `powkiddy-v20.dts` 生成；我们手上的字节级原件来自预编译 `boot_package.fex` 解包（含块对齐填充，因此直接用 `dtc` 重编 `.dts` 的大小 148,807 B 与块大小 153,088 B 不同，要对齐 100% 字节哈希请用下面的解包方法获取 `dtb.bin`）。
   - Linux 6.6 运行时真正使用的设备树是我们编译的 `sun50iw10p1-powkiddy-v20.dtb`（嵌入 Android `boot.img` 尾部；U-Boot `0005` 补丁处理 `CONFIG_OF_BOARD` 下 `bootm` 的 DTB 选择）。v0.22 的 DTB 为 81,928 B，SHA256：`8f09fb5f76d97a19b0b13416d3f40ce4ae45656953c73f7036b1cc803f7987c2`。
2. **打包工具**：`boot_package.cfg` + `monitor.bin` + `scp.bin` + `dtb.bin` + 自编译 `u-boot.bin` 通过 `dragonsecboot -pack boot_package.cfg` 打包成 `boot_package.fex`，对齐/截断到分区固定大小 `884,736` 字节（`0xD8000`），写入 TF 卡 raw `0x1004000` 偏移（`seek=2080` 以 512B 扇区计；仅写该 884,736 字节，不动 `0x20000` 的 boot0 和 p1~p5）。

## 3. 一键自获取与 SHA256 核对脚本（Linux/WSL）

```bash
#!/usr/bin/env bash
set -euo pipefail
mkdir -p knulli-verify/boot_package
cd knulli-verify

K_MAIN="https://raw.githubusercontent.com/knulli-cfw/knulli-linux/knulli-main/package/boot/uboot-a133"
DIST="https://raw.githubusercontent.com/knulli-cfw/distribution/ab3a6809286b3cff1648fb8c96a0200bc869beb6/board/batocera/allwinner/a133/powkiddy-v20/partitions"

# 1) 直接下载 KNULLI 仓库预置的 boot0、cfg、monitor、scp、解包工具
curl -fL "$K_MAIN/powkiddy-v20/boot0.img" -o boot0.img
curl -fL "$K_MAIN/powkiddy-v20/boot_package/boot_package.cfg" -o boot_package/boot_package.cfg
curl -fL "$K_MAIN/powkiddy-v20/boot_package/monitor.bin" -o boot_package/monitor.bin
curl -fL "$K_MAIN/powkiddy-v20/boot_package/scp.bin" -o boot_package/scp.bin
curl -fL "$K_MAIN/extract_boot_package.py" -o extract_boot_package.py

# 2) 下载预编译 boot_package.fex 并解包，取其中的 dtb.bin（同时交叉验证 monitor/scp）
curl -fL "$DIST/boot_package.fex" -o boot_package.fex
python3 extract_boot_package.py boot_package.fex

# 3) 校验全部 SHA256（sha256sum -c 应全部输出 OK）
sha256sum -c <<'EOF'
638d5d75f9d348a4fbcadb901a2c102fd88148900c3d186acc7ae6d4095784c4  boot0.img
7da78360a3ad56042cf4f4c76c87bbd73f0466fdb58fda7f3e4b9c253c32b017  boot_package/boot_package.cfg
6641103d93eb7aa45e57b67e3923c2dc098794e974187cb4b295505fca5bd9c9  boot_package/monitor.bin
2b997e567cbb240e06285e0b95e915c64cd0f95bb47127d73fac85be286239f2  boot_package/scp.bin
e560a7d06dc34f877bd696ac5e177ce9d3e3f57db39aa5a63c7ce72a79b247ec  output_blocks/dtb.bin
EOF

cp output_blocks/dtb.bin boot_package/dtb.bin
# 之后把自编译的 u-boot.bin 放进 boot_package/，再执行 dragonsecboot -pack boot_package.cfg
```
