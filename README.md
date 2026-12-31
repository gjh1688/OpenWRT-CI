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
- 配套 kmods 包：例如 USB 网卡、USB 存储、Btrfs/ksmbd、NVMe、bonding、TUN、WireGuard 等编译为独立 `kmod-*.ipk`，**不进入固件**，与固件同批发到 Release，需要时手动安装

**已移除：** 代理/科学上网类（OpenClash、PassWall、Nikki、momo、homeproxy、mosdns）、下载与文件共享（qBittorrent、Samba、WebDAV/CHFS、OpenList）、DDNS、测速与网络向导、定时重启、WOL、磁盘管理以及其他全部第三方插件与主题。

## 无线配置

- 2.4GHz 与 5GHz 使用**同一个 SSID：`GG_H`**，**开放网络、不加密**
- 启用 802.11k / 802.11v 与 BSS Transition，辅助终端获取同 SSID 的其他频段信息并发起漫游
- 2.4GHz 设为 20MHz 带宽、发射功率 17dBm；5GHz 设为最高 80MHz、发射功率 20dBm，通过功率差引导近处手机与电脑优先连接 5GHz，距离变远或 5GHz 信号衰减后自动回落 2.4GHz
- 信道均设为自动，由驱动自动选择较优信道

> 说明：802.11r 快速漫游在开放无密码网络下兼容性不稳定，故未启用；实际切换由终端结合 802.11k/v 与信号强度自主完成。

## 登录信息

- 管理地址：`192.168.10.1`
- 登录密码：无（首次登录时自行设置）
- Wi-Fi 名称：`GG_H`（无密码）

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
