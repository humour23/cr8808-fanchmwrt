#
# Redmi AX3000 / CR8808 专用 board-2.bin
#
# FanchmWrt 的 ipq-wifi 包从上游 qca-wireless.git 取板文件，本项目没法往
# 上游推，所以单独做一个本地包，直接把 M81/M79 两版 2.4G 与 5G 的
# board-2.bin 装进镜像。
#
include $(TOPDIR)/rules.mk

PKG_NAME:=ipq-wifi-redmi_ax3000
PKG_RELEASE:=1

include $(INCLUDE_DIR)/package.mk

define Package/ipq-wifi-redmi_ax3000
  SECTION:=firmware
  CATEGORY:=Firmware
  TITLE:=board-2.bin for Redmi AX3000 (CR8806/CR8808/CR8809)
  DEPENDS:=+ath11k-firmware-ipq5018-qcn6122
  CONFLICTS:=ipq-wifi-ipq5018
endef

define Package/ipq-wifi-redmi_ax3000/description
 Board calibration (BDF) for the Xiaomi Redmi AX3000 family
 (IPQ5018 + QCN6102). Covers both M81 and M79 mainboard variants.
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef

define Build/Compile
endef

define Package/ipq-wifi-redmi_ax3000/install
	$(INSTALL_DIR) $(1)/lib/firmware/ath11k/IPQ5018/hw1.0
	$(INSTALL_DATA) ./files/board-ipq5018.bin $(1)/lib/firmware/ath11k/IPQ5018/hw1.0/board-2.bin
	$(INSTALL_DIR) $(1)/lib/firmware/ath11k/QCN6122/hw1.0
	$(INSTALL_DATA) ./files/board-qcn6122.bin $(1)/lib/firmware/ath11k/QCN6122/hw1.0/board-2.bin
endef

$(eval $(call BuildPackage,ipq-wifi-redmi_ax3000))
