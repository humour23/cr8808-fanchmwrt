#!/usr/bin/env bash
# 把 CR8808 设备支持移植进 FanchmWrt 源码树，并生成 .config
set -euo pipefail

SRC="${SRC:?SRC 未设置}"
KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SRC"

echo "=== 1/9 目标检查 ==="
[ -f target/linux/qualcommax/image/ipq50xx.mk ] \
  || { echo "ERROR: 该分支没有 qualcommax/ipq50xx 子目标"; exit 1; }
grep -n 'KERNEL_PATCHVER' target/linux/qualcommax/Makefile || true
grep -n 'DEVICE_DTS_DIR' target/linux/qualcommax/image/Makefile || true

echo "=== 2/9 feeds update ==="
./scripts/feeds update -a >feeds-update.log 2>&1 || { tail -60 feeds-update.log; exit 1; }
echo "=== 3/9 feeds install ==="
./scripts/feeds install -a >feeds-install.log 2>&1 || { tail -60 feeds-install.log; exit 1; }

echo "=== 4/9 安装 DTS + 设备定义 ==="
cp "$KIT/dts/ipq5018-redmi_ax3000.dts" target/linux/qualcommax/dts/
if grep -q 'Device/redmi_ax3000' target/linux/qualcommax/image/ipq50xx.mk; then
	echo "  设备定义已存在，跳过"
else
	cat "$KIT/mk/redmi_ax3000.mk" >>target/linux/qualcommax/image/ipq50xx.mk
	echo "  已追加 Device/redmi_ax3000"
fi
ls -l target/linux/qualcommax/dts/ipq5018-redmi_ax3000.dts

echo "=== 5/9 安装本地 ipq-wifi 包（CR8808 BDF）==="
rm -rf package/firmware/ipq-wifi-redmi_ax3000
cp -a "$KIT/package/ipq-wifi-redmi_ax3000" package/firmware/
BDF_DIR=package/firmware/ipq-wifi-redmi_ax3000/files
mkdir -p "$BDF_DIR"
# board-2.bin 是二进制，不在配方仓库里存，编译时从社区移植仓库取
BDF_BASE="https://raw.githubusercontent.com/hzyitc/openwrt-redmi-ax3000/ipq50xx-pr/package/firmware/ipq-wifi/src"
curl -fsSL -o "$BDF_DIR/board-ipq5018.bin" "$BDF_BASE/board-redmi_ax3000.ipq5018"
curl -fsSL -o "$BDF_DIR/board-qcn6122.bin" "$BDF_BASE/board-redmi_ax3000.qcn6122"
ls -l "$BDF_DIR"
for f in "$BDF_DIR"/*.bin; do
	head -c 16 "$f" | grep -q 'QCA-ATH11K-BOARD' || { echo "ERROR: $f 不是 board-2.bin"; exit 1; }
done
echo "  OK   BDF 已就位"

echo "=== 6/9 打补丁：caldata 提取 + 网络接口映射 ==="
python3 "$KIT/scripts/patch_tree.py" "$SRC"

echo "=== 7/9 叠加客制化 files（11v 默认配置） ==="
mkdir -p files
cp -a "$KIT/files/." files/
chmod 0755 files/etc/uci-defaults/* 2>/dev/null || true
find files -type f | sed 's/^/  /'

echo "=== 8/9 hostapd full 的 WNM（11v）自检 ==="
if grep -qx 'CONFIG_WNM=y' package/network/services/hostapd/files/hostapd-full.config; then
	echo "  OK   hostapd-full.config 含 CONFIG_WNM"
else
	echo "  ERROR: hostapd-full.config 没有 CONFIG_WNM，11v 起不来"
	exit 1
fi

echo "=== 9/9 生成 .config 并校核 ==="
cat >.config <<'EOF'
CONFIG_TARGET_qualcommax=y
CONFIG_TARGET_qualcommax_ipq50xx=y
CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_redmi_ax3000=y
CONFIG_TARGET_MULTI_PROFILE=n
EOF
make defconfig >/dev/null
cat "$KIT/config/cr8808.fragment" >>.config
make defconfig >/dev/null

must=(
	"CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_redmi_ax3000=y"
	"CONFIG_PACKAGE_ipq-wifi-redmi_ax3000=y"
	"CONFIG_PACKAGE_ath11k-firmware-ipq5018-qcn6122=y"
	"CONFIG_PACKAGE_wpad-openssl=y"
	"CONFIG_PACKAGE_kmod-fwx=y"
	"CONFIG_PACKAGE_fwxd=y"
	"CONFIG_PACKAGE_luci-theme-fanchmwrt=y"
)
fail=0
for k in "${must[@]}"; do
	if grep -qx "$k" .config; then echo "  OK   $k"; else echo "  MISS $k"; fail=1; fi
done
if grep -qx 'CONFIG_PACKAGE_wpad-basic-mbedtls=y' .config; then
	echo "  ERROR: wpad-basic-mbedtls 仍被选中，会把 11v 降级掉"; fail=1
else
	echo "  OK   wpad-basic-mbedtls 已排除"
fi
fwxn=$(grep -c '^CONFIG_PACKAGE_luci-app-fwx-.*=y$' .config || true)
echo "  luci-app-fwx-* ：$fwxn"
[ "$fail" -eq 0 ] || { echo "ERROR: 配置未生效"; exit 1; }
echo "=== 适配树就绪 ==="
