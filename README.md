# FanchmWrt for Redmi AX3000 / Xiaomi CR8808

在 GitHub Actions 上云编译 **FanchmWrt（26.11 snapshot，内核 6.18）**，目标设备是
Redmi AX3000 运营商版 —— 小米 **CR8808**（同族 CR8806 / CR8809）。

## 为什么需要这个仓库

FanchmWrt 主线（25.12.6 与 26.11）的 `qualcommax/ipq50xx` 里**没有** CR880x 设备定义，
OpenWrt 上游同样没有。所以这里做的是**设备移植**，不是改配置重编：

| 组成 | 来源 |
| --- | --- |
| 设备树（GPIO、LED、按键、QCA8337 端口、MDIO 复位、U-Boot 启动参数） | 社区 `hzyitc/openwrt-redmi-ax3000` 反推 + 实机 GPIO 表 |
| 节点写法（`&wifi` / `&wifi1` / `qcn6122.dtsi` / `gmac0` / `ethernet-switch`） | FanchmWrt 6.18 的 `ipq5018-mr3000d-ci`、`ipq5018-redmi-ax5400` |
| 2.4G / 5G 校准 BDF（board-2.bin） | 社区移植包，M81 / M79 两版 board_id 都在内 |
| caldata 提取（ART 偏移 0x1000 / 0x26800） | FanchmWrt `ipq50xx` 的 caldata 脚本扩展 |
| 全功能 wpad + 11k/11v 默认开启 | 同 XDR6088 仓库的做法（`wpad-openssl`） |

## 硬件要点

- SoC：IPQ5018（2x2 2.4G）+ QCN6102（2x2 5G，走 AHB / userpd2）
- 交换：QCA8337，LAN1-3 + WAN 千兆，CPU 走 SGMII
- Flash：128MB SPI-NAND，原厂 U-Boot 双槽（`rootfs` / `rootfs_1`）
- 分区：**不写死在 DTS**，由原厂 U-Boot 通过 cmdline `mtdparts` 传给内核
  （分区名 `0:art` / `rootfs` / `rootfs_1`），避免猜错分区表

## 主板版本

| 版本 | 2.4G FEM | `board_id` |
| --- | --- | --- |
| M81 | CTR66266 | `0x24`（DTS 默认） |
| M79 | MXD7223 | `0x10` |

BDF 容器里两版都在，若你的机器是 M79 而 2.4G 功率明显偏低，把
`dts/ipq5018-redmi_ax3000.dts` 里 `&wifi` 的 `qcom,board_id` 改成 `<0x10>` 重编即可。

## 刷机

产物是 `*-squashfs-nand-factory.ubi`，用原厂 U-Boot 走 TFTP 写 `rootfs_1`，
**不动引导和分区表**，刷坏可用小米修复工具回原厂：

```
tftpboot 0x44000000 openwrt-qualcommax-ipq50xx-redmi_ax3000-squashfs-nand-factory.ubi
flash rootfs_1
setenv flag_try_sys2_failed 0
setenv flag_boot_rootfs 1
setenv flag_last_success 1
saveenv
reset
```

管理地址 `192.168.1.1`，首次启动 60~90 秒。

## 状态

移植版，**未经真机验证**。已知未做的部分：

- 网口 MAC 目前走随机（原厂 ART 里的 MAC 未映射到 gmac，后续可补 nvmem 或首启脚本）
- 2.4G 主板版本切换需要改 DTS 重编，未做运行时自动识别
