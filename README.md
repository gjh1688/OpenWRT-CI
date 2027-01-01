# OpenWRT-CI 精简版

基于 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI) 上游同步后定制的极简 OpenWrt 云编译配置。目标是最小的固件体积、最快的启动与编译速度，只保留日常联网必需的功能。

## 支持设备

仅生成以下两个 WIFI-YES 固件：

| 配置 | 平台 | 设备 | 保留的发行文件 |
| --- | --- | --- | --- |
| `MEDIATEK-WIFI-YES` | mediatek/filogic | CMCC RAX3000Me（NAND） | `cmcc_rax3000me-nand-*` 引导文件及 `cmcc_rax3000me-squashfs-sysupgrade.itb` |
| `IPQ807X-WIFI-YES` | qualcommax/ipq807x | Redmi AX6（stock layout） | `redmi_ax6-stock-squashfs-*` |

构建源码：[VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt) 的 `owrt` 分支。

## 预装内容

**仅保留：**

- 基础系统：LuCI（中文）、防火墙、软件包管理、Router Tool、ip-full
- 硬件加速与 NAT：nftables 硬件流卸载（`kmod-nft-offload`）、Fullcone NAT（`fullconenat-sonic`）、MediaTek 加密加速（`kmod-cryptodev` / `kmod-tls`）
- 功能插件：`natmapt`（含 LuCI）、UPnP、Vantage 主题
- 配套 kmods 压缩包：例如 USB 网卡、USB 存储、Btrfs/ksmbd、NVMe、bonding、TUN、WireGuard 等编译为独立 `kmod-*.apk`，**不进入固件**，统一打包为单个 `kmods-*.zip` 与固件同批发到 Release；需要时下载解压，在路由器"系统 → 软件包"页手动安装

**已移除：** 代理/科学上网类（OpenClash、PassWall、Nikki、momo、homeproxy、mosdns）、下载与文件共享（qBittorrent、Samba、WebDAV/CHFS、OpenList）、DDNS、测速与网络向导、定时重启、WOL、磁盘管理以及其他全部第三方插件与主题。

## 无线配置

- 2.4GHz 与 5GHz 使用**同一个 SSID：`GG_H2`**，**WPA2-PSK（AES/CCMP）加密，密码 `1111111111`**
- 两频段的 SSID、加密方式与密码完全一致，手机和电脑将其识别为同一网络，可在频段间无缝重关联
- 启用 802.11k（RRM 邻频信息）、802.11v（BSS Transition）、MBO（多频段操作）与 802.11r（FT-PSK 快速重关联，本地生成密钥，无需 RADIUS），辅助终端自动选择并发起频段切换；PMF 设为可选（802.11w=1，满足 MBO 要求且不排斥旧设备）
- 2.4GHz：20MHz 带宽、发射功率 17dBm；5GHz：最高 80MHz、发射功率 20dBm；信道自动
- 近处终端优先连接速率更高的 5GHz；距离变远或 5GHz 信号受遮挡衰减后自动回落覆盖更稳的 2.4GHz，无需手动切换

> 说明：优先采用 WPA2-PSK/AES 而非 WPA3-only，以保证旧款笔记本、手机及智能家居设备均可连接。若个别老设备在 802.11r 下出现连接不稳定，可在 LuCI 无线设置中单独关闭该频段的 802.11r，其余配置不受影响。

## 登录信息

- 管理地址：`192.168.10.1`
- 登录密码：无（首次登录时自行设置）
- Wi-Fi 名称：`GG_H2`，密码：`1111111111`

## 构建方式

**已取消自动编译**：仓库不含 `schedule` 定时触发与 `workflow_run` 连动触发，也不会自动清理历史 Release。

需要更新固件时，在 Actions 页面手动运行 `Build` 工作流（或 `workflow_dispatch`），一次构建上述两个配置并分别发布 Release。可选参数：

- `PACKAGE`：临时追加/覆盖 `.config` 配置项
- `TEST`：仅生成配置文件、不编译固件

## 目录说明

- `.github/workflows/Build.yml`：唯一手动构建入口
- `.github/workflows/WRT-CORE.yml`：公用编译核心（含 kmods 收集、产物过滤与发行说明）
- `Scripts/`：精简后的包引入与默认设置脚本（含双频合一无线注入）
- `Config/`：通用配置与两个目标设备的配置清单
