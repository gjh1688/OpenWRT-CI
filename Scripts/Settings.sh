#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

#移除luci-app-attendedsysupgrade
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "/attendedsysupgrade/d" {} +
#修改默认主题
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" {} +
#修改immortalwrt.lan关联IP
find ./feeds/luci/modules/luci-mod-system/ -type f -name "flash.js" -exec sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" {} +
#添加编译日期标识
find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js" -exec sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ $WRT_MARK-$WRT_DATE')/g" {} +

#修改默认WIFI账号密码（双频统一 SSID 与 WPA2 密码，保证手机/电脑跨频段无缝认证）
WIFI_UC="./package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
ROUTER_TOOL="./package/viking/luci-app-router-tool/root/etc/config/router-tool"
for file in "$ROUTER_TOOL" "$WIFI_UC"; do
	[ -f "$file" ] && sed -i "s/ssid '.*'/ssid '$WRT_SSID'/g; s/key '.*'/key '$WRT_WORD'/g" "$file"
done

#统一双频 SSID/加密，启用 802.11k/v/r、MBO、BSS Transition 与功率差频段引导
if [ -f "$WIFI_UC" ]; then
	python3 - "$WIFI_UC" <<'PY'
import sys

path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    src = f.read()

def sub(old, new):
    global src
    if old not in src:
        raise SystemExit('Wi-Fi patch target not found: ' + old[:100])
    src = src.replace(old, new, 1)

# 2.4G 17dBm / 5G 20dBm：5G 频段路径损耗更大，加上 3dB 功率差，
# 使终端近处优先选 5G，远离或遮挡后自动回落覆盖更稳的 2.4G。
sub("\t\t\t\tradio: radio_id == null ? null : '' + radio_id,",
    "\t\t\t\tradio: radio_id == null ? null : '' + radio_id,\n"
    "\t\t\t\ttxpower: lower_band == '2g' ? '17' : (lower_band == '5g' ? '20' : null),")

# 两频段保持完全一致的 SSID、加密与密码，使客户端把它们视为同一网络的两个频段；
# 802.11k(RRM) 提供邻频信息，802.11v(BSS Transition)+MBO 辅助跨频段引导，
# 802.11r(FT, psk 本地生成密钥) 缩短跨频段重关联时间。
# MBO 与 RSN 同用时 hostapd 要求开启 802.11w；这里用 '1'(PMF 可选)，
# 兼容不支持 PMF 的旧设备，同时满足 MBO 启动条件。
sub(
    "\t\t\t\tssid: defaults?.ssid || (ap_defaults ? default_ssid(band_name, rband.default_channel ?? band.default_channel) : 'OWRT'),\n"
    "\t\t\t\tencryption: defaults?.encryption || (sae ? 'sae+ccmp' : 'psk2+ccmp'),\n"
    "\t\t\t\tieee80211w: sae ? '2' : null,\n"
    "\t\t\t\tkey: defaults?.key || (ap_defaults && preset ? preset.key : '12345678'), disabled: needs_country ? '1' : '0'",
    "\t\t\t\tssid: defaults?.ssid || (ap_defaults && preset ? preset.ssid : 'OWRT'),\n"
    "\t\t\t\tencryption: defaults?.encryption || (sae ? 'sae+ccmp' : 'psk2+ccmp'),\n"
    "\t\t\t\tieee80211w: sae ? '2' : (ap_defaults ? '1' : null),\n"
    "\t\t\t\tieee80211k: ap_defaults ? '1' : null,\n"
    "\t\t\t\tbss_transition: ap_defaults ? '1' : null,\n"
    "\t\t\t\tmbo: ap_defaults ? '1' : null,\n"
    "\t\t\t\tieee80211r: ap_defaults ? '1' : null,\n"
    "\t\t\t\tmobility_domain: ap_defaults ? '4f57' : null,\n"
    "\t\t\t\tft_psk_generate_local: ap_defaults ? '1' : null,\n"
    "\t\t\t\tft_over_ds: ap_defaults ? '0' : null,\n"
    "\t\t\t\tkey: defaults?.key || (ap_defaults && preset ? preset.key : '12345678'), disabled: needs_country ? '1' : '0'")

with open(path, 'w', encoding='utf-8') as f:
    f.write(src)
print('Wi-Fi defaults patched: unified SSID/PSK, 802.11k/v/r, MBO, BSS transition, band power steering')
PY
fi

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认IP地址
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $CFG_FILE
#修改默认主机名
sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" $CFG_FILE

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >> ./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >> ./.config
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME=y" >> ./.config
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME-config=y" >> ./.config

#引入私有扩展配置
if [ -f "$GITHUB_WORKSPACE/Config/PRIVATE.txt" ]; then
	echo "Applying private configurations from PRIVATE.txt..."
	cat $GITHUB_WORKSPACE/Config/PRIVATE.txt >> ./.config
fi

#手动调整的插件
if [ -n "$WRT_PACKAGE" ]; then
	echo -e "$WRT_PACKAGE" >> ./.config
fi

#高通平台调整
DTS_PATH="./target/linux/qualcommax/dts/"
if [[ "${WRT_TARGET^^}" == *"QUALCOMMAX"* ]]; then
	#无WIFI配置调整Q6大小
	if [[ "$WRT_WIFI" == "WIFI-NO" ]]; then
		find $DTS_PATH -type f ! -iname '*nowifi*' -exec sed -i 's/ipq\(6018\|8074\).dtsi/ipq\1-nowifi.dtsi/g' {} +
		echo "qualcommax set up nowifi successfully!"
	fi
fi
