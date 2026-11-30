
define Device/redmi_ax3000
	$(call Device/FitImageLzma)
	$(call Device/UbiFit)
	DEVICE_VENDOR := Redmi
	DEVICE_MODEL := AX3000 (CR8808)
	DEVICE_ALT0_VENDOR := Xiaomi
	DEVICE_ALT0_MODEL := CR8806
	DEVICE_ALT1_VENDOR := Xiaomi
	DEVICE_ALT1_MODEL := CR8809
	DEVICE_DTS := ipq5018-redmi_ax3000
	DEVICE_DTS_CONFIG := config@mp02.1
	SOC := ipq5018
	BLOCKSIZE := 128k
	PAGESIZE := 2048
	IMAGE_SIZE := 59392k
	NAND_SIZE := 128m
	DEVICE_PACKAGES := ath11k-firmware-ipq5018-qcn6122 ipq-wifi-redmi_ax3000
endef
TARGET_DEVICES += redmi_ax3000
