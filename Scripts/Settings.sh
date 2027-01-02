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

# 5G 兼容性与漫游优化：
# 1) 固定 country=CN、5G 非 DFS 信道 36 + HE160，避开 US regdom 自动选到 DFS/5.8G 信道
#    （国行华为手机对 DFS / 部分 5.8G 信道支持差，会只连 2.4G）；
# 2) 双频同 SSID/密码，用 2.4G 14dBm / 5G 20dBm 功率差 + 802.11k/v(RRM/BSS Transition)
#    引导终端近处优选 5G、远端回落 2.4G；
# 3) 不启用 802.11r(FT-PSK)、MBO 与 802.11w(PMF)：OpenWrt FS#4201 及大量实测表明
#    802.11r+PMF/MBO 组合会导致华为等 Android 终端关联/漫游异常，且 Windows 不支持 PSK 模式 FT。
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

# 强制中国区 regulatory domain，避免默认 US 导致 5G 落到 DFS / 非国行信道
sub("let country = uc(configured_country || 'US');",
    "let country = 'CN';")

# 5G 带宽上限由上游 80MHz 放宽到 160MHz（HE160/VHT160 按驱动能力自动选择；
# 两款目标设备 MT7981B、QCN5054 均支持 2x2 HE160，硬件不支持时按 band.max_width 自动回落）
sub(
    "\t\t\tlet width = band.max_width;\n"
    "\t\t\tif (band_name == \"2G\")\n"
    "\t\t\t\twidth = 20;\n"
    "\t\t\telse if (width > 80)\n"
    "\t\t\t\twidth = 80;",
    "\t\t\tlet width = band.max_width;\n"
    "\t\t\tif (band_name == \"2G\")\n"
    "\t\t\t\twidth = 20;\n"
    "\t\t\telse if (band_name == \"5G\" && width > 160)\n"
    "\t\t\t\twidth = 160;\n"
    "\t\t\telse if (width > 80)\n"
    "\t\t\t\twidth = 80;")

# 关闭自动最大信道计划：避免 5G 落到 DFS 信道，带宽由上面的 160MHz 上限决定
sub("plan = maximum_channel_plan(ap.modes, blocks, {});",
    "plan = null;")

# 5G 固定 36 非 DFS 信道，2.4G 保持 20MHz；清空自动信道计划字段
sub(
    "\t\t\tset_section(name, 'wifi-device', {\n"
    "\t\t\t\ttype: 'mac80211', ...id, band: lower_band, channel: '' + channel,\n"
    "\t\t\t\thtmode, auto_htmode, channels, country,",
    "\t\t\tset_section(name, 'wifi-device', {\n"
    "\t\t\t\ttype: 'mac80211', ...id, band: lower_band,\n"
    "\t\t\t\tchannel: lower_band == '5g' ? '36' : 'auto',\n"
    "\t\t\t\thtmode: lower_band == '5g' ? htmode : 'HT20',\n"
    "\t\t\t\tauto_htmode: null, channels: null, country,")

# 2.4G 14dBm / 5G 20dBm：5GHz 路径损耗更大，6dB 功率差配合带宽差引导近处优先 5G
sub("\t\t\t\tradio: radio_id == null ? null : '' + radio_id,",
    "\t\t\t\tradio: radio_id == null ? null : '' + radio_id,\n"
    "\t\t\t\ttxpower: lower_band == '2g' ? '14' : (lower_band == '5g' ? '20' : null),")

# 双频统一 SSID/加密/密码；启用 802.11k(RRM) 与 802.11v(BSS Transition)
# 不启用 802.11r / MBO / 802.11w，保证华为、Windows 等终端 5G 正常关联
sub(
    "\t\t\t\tssid: defaults?.ssid || (ap_defaults ? default_ssid(band_name, rband.default_channel ?? band.default_channel) : 'OWRT'),\n"
    "\t\t\t\tencryption: defaults?.encryption || (sae ? 'sae+ccmp' : 'psk2+ccmp'),\n"
    "\t\t\t\tieee80211w: sae ? '2' : null,\n"
    "\t\t\t\tkey: defaults?.key || (ap_defaults && preset ? preset.key : '12345678'), disabled: needs_country ? '1' : '0'",
    "\t\t\t\tssid: defaults?.ssid || (ap_defaults && preset ? preset.ssid : 'OWRT'),\n"
    "\t\t\t\tencryption: defaults?.encryption || (sae ? 'sae+ccmp' : 'psk2+ccmp'),\n"
    "\t\t\t\tieee80211k: ap_defaults ? '1' : null,\n"
    "\t\t\t\tbss_transition: ap_defaults ? '1' : null,\n"
    "\t\t\t\trrm_neighbor_report: ap_defaults ? '1' : null,\n"
    "\t\t\t\trrm_beacon_report: ap_defaults ? '1' : null,\n"
    "\t\t\t\tkey: defaults?.key || (ap_defaults && preset ? preset.key : '12345678'), disabled: needs_country ? '1' : '0'")

with open(path, 'w', encoding='utf-8') as f:
    f.write(src)
print('Wi-Fi patched: country=CN, 5G ch36/HE160, 2.4G 14dBm/5G 20dBm, unified SSID, 802.11k/v only')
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
