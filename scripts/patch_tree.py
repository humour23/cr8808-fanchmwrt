#!/usr/bin/env python3
"""把 redmi,ax3000 的 caldata 提取与网络接口映射插进 FanchmWrt 的 ipq50xx 脚本。

两个改动都很小，但直接用 sed 容易破坏 case 结构，这里按锚点行插入。
"""
import sys
import io

SRC = sys.argv[1]

CALDATA = f"{SRC}/target/linux/qualcommax/ipq50xx/base-files/etc/hotplug.d/firmware/11-ath11k-caldata"
NETWORK = f"{SRC}/target/linux/qualcommax/ipq50xx/base-files/etc/board.d/02_network"

CASE_24G = """\tredmi,ax3000)
\t\tart=$(find_mtd_part "0:art")
\t\t[ -n "$art" ] || art=$(find_mtd_part "0:ART")
\t\t[ -n "$art" ] && dd if="$art" of=/lib/firmware/$FIRMWARE bs=512 skip=8 count=256 2>/dev/null
\t\tmac_part="0:art"
\t\t[ -n "$(find_mtd_part 0:art)" ] || mac_part="0:ART"
\t\twlan_mac=$(mtd_get_mac_binary $mac_part 0)
\t\t[ -n "$wlan_mac" ] && ath11k_patch_mac $wlan_mac 0
\t\tath11k_set_macflag
\t\tath11k_remove_regdomain
\t\t;;
"""

CASE_5G = """\tredmi,ax3000)
\t\tart=$(find_mtd_part "0:art")
\t\t[ -n "$art" ] || art=$(find_mtd_part "0:ART")
\t\t[ -n "$art" ] && dd if="$art" of=/lib/firmware/$FIRMWARE bs=512 skip=308 count=256 2>/dev/null
\t\tmac_part="0:art"
\t\t[ -n "$(find_mtd_part 0:art)" ] || mac_part="0:ART"
\t\twlan_mac=$(mtd_get_mac_binary $mac_part 0)
\t\t[ -n "$wlan_mac" ] && ath11k_patch_mac $(macaddr_add $wlan_mac 1) 0
\t\tath11k_set_macflag
\t\tath11k_remove_regdomain
\t\t;;
"""


def insert_after_case(lines, firmware_header, block):
    """在 `"xxx.wifi.bin")` 之后的 `case "$board" in` 下方插入 block。"""
    for i, line in enumerate(lines):
        if line.strip() == firmware_header:
            for j in range(i + 1, min(i + 6, len(lines))):
                if lines[j].strip() == 'case "$board" in':
                    if "redmi,ax3000)" in "".join(lines[j:j + 30]):
                        print(f"  {firmware_header}: 已打过补丁")
                        return False
                    lines.insert(j + 1, block)
                    print(f"  {firmware_header}: 已插入 caldata 分支")
                    return True
    raise SystemExit(f"ERROR: 找不到 {firmware_header} 的 case 锚点")


def main():
    with io.open(CALDATA, encoding="utf-8") as f:
        lines = f.readlines()
    changed = False
    changed |= insert_after_case(
        lines, '"ath11k/IPQ5018/hw1.0/cal-ahb-c000000.wifi.bin")', CASE_24G)
    changed |= insert_after_case(
        lines, '"ath11k/QCN6122/hw1.0/cal-ahb-b00a040.wifi.bin")', CASE_5G)
    if changed:
        with io.open(CALDATA, "w", encoding="utf-8") as f:
            f.writelines(lines)

    with io.open(NETWORK, encoding="utf-8") as f:
        nl = f.readlines()
    if any("redmi,ax3000)" in l for l in nl):
        print("  02_network: 已打过补丁")
        return
    start = next(i for i, l in enumerate(nl) if "ipq50xx_setup_interfaces()" in l)
    end = next(i for i in range(start, len(nl)) if nl[i].strip() == "esac")
    block = ['\tredmi,ax3000)\n',
             '\t\tucidef_set_interfaces_lan_wan "lan1 lan2 lan3" "wan"\n',
             '\t\t;;\n']
    nl[end:end] = block
    with io.open(NETWORK, "w", encoding="utf-8") as f:
        f.writelines(nl)
    print("  02_network: 已插入 lan/wan 映射")


if __name__ == "__main__":
    main()
