# OpenWRT-CI（gjh1688 定制版）

基于 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI) 的个人定制云编译项目，编译源码为 [VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt) `owrt` 分支（`owrt-27.01` 期）。

## 支持设备（仅两款）

| 平台 | 设备 | 产物 |
|---|---|---|
| MediaTek filogic（MT7981） | CMCC RAX3000Me（NAND） | `cmcc_rax3000me-nand-*` 引导文件 + `cmcc_rax3000me-squashfs-sysupgrade.itb` |
| Qualcomm ipq807x | 红米 AX6（官方分区） | `redmi_ax6-stock-squashfs-factory-*.ubi` + `*-sysupgrade-*.bin` |

## 固件预装（精简版）

- 基础系统：LuCI（中文）、防火墙、`package-manager`、`ip-full`、Router Tool
- 网络加速：Fullcone NAT（`fullconenat-sonic`）、nft flowtable 硬件加速、natmapt + Luci 管理页、UPnP
- 主题：Vantage
- 其余代理、下载、文件共享、DDNS 等插件一律不预装

## 内核模块（kmods）

USB 网卡/存储、Btrfs、ksmbd、NVMe、bonding、TUN、WireGuard 等扩展模块编译为独立 `kmod-*.apk`，统一打包为**单个 `kmods-*.zip`** 随固件发布到 Release，解压后在路由器"系统 → 软件包"页手动安装，不占用固件空间。

## WiFi 说明

- 2.4GHz 与 5GHz 使用**同一个 SSID：`GG_H2`**，**WPA2-PSK（AES/CCMP）加密，密码 `1111111111`**
- 启用 802.11k（RRM）/ 802.11v（BSS Transition）/ 802.11r（FT-PSK）+ MBO + PMF（可选）
- 2.4G 17dBm / 20MHz，5G 20dBm / 80MHz：功率差与带宽差引导手机、电脑自动驻留最佳频段，近距优先 5G，远离或遮挡后自动回落 2.4G

## 登录信息

- 管理地址：`192.168.10.1`
- 默认登录密码：无（首次登录后请自行设置）
- WiFi 名称：`GG_H2`，密码：`1111111111`

## 构建方式

**已取消全部自动编译**，仅在 GitHub Actions 的 `Build` 工作流中手动触发（`workflow_dispatch`），可选 `TEST` 参数仅输出配置不编译。

## 目录简要说明

- `workflows` —— 自定义 CI 配置（`Build.yml` 唯一入口 + `WRT-CORE.yml` 编译核心）
- `Scripts` —— 自定义脚本（Packages 精简插件源码、Settings WiFi 优化、Handles 兼容修补）
- `Config` —— 自定义配置（`GENERAL.txt` 通用精简配置 + 两款设备配置）

## 上游链接

- 编译核心：https://github.com/VIKINGYFY/OpenWRT-CI
- 自用版源码：https://github.com/VIKINGYFY/immortalwrt.git
- U-BOOT（联发科全新版）：https://github.com/VIKINGYFY/UBOOT-CI/releases
