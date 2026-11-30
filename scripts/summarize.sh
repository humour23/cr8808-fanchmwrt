#!/usr/bin/env bash
# 收集产物到 out/，顺便生成 sha256sums 与刷机说明
set -uo pipefail
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WS="${GITHUB_WORKSPACE:-$KIT}"
SRC="${SRC:-$WS/openwrt}"
OUT="$WS/out"
mkdir -p "$OUT"

D="$SRC/bin/targets/qualcommax/ipq50xx"
if [ -d "$D" ]; then
	find "$D" -maxdepth 1 -type f \
		\( -name '*redmi_ax3000*factory.ubi' -o -name '*redmi_ax3000*sysupgrade.bin' \) \
		-exec cp -v {} "$OUT"/ \;
fi

if ls "$OUT"/*.ubi >/dev/null 2>&1; then
	cat > "$OUT/刷机说明.txt" <<'NOTE'
Redmi AX3000 / CR8808 刷机（原厂 U-Boot，不改引导，可恢复）

1. 把 *factory.ubi 放到本机 TFTP 目录（与原厂一致的网段）。
2. 断电，按住 reset 上电进 U-Boot 控制台。
3. 命令：
   tftpboot 0x44000000 openwrt-qualcommax-ipq50xx-redmi_ax3000-squashfs-nand-factory.ubi
   flash rootfs_1
   setenv flag_try_sys2_failed 0
   setenv flag_boot_rootfs 1
   setenv flag_last_success 1
   saveenv
   reset
4. 首次启动约 60~90 秒，管理地址 192.168.1.1，无密码。

注意：只写 rootfs_1，原厂分区表和引导不动；
刷坏了可以用小米修复工具 / TFTP 回原厂固件。
NOTE
fi

cd "$OUT" && sha256sum *.ubi *.bin 2>/dev/null > sha256sums || true
ls -l "$OUT"
