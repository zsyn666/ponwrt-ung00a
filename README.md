# PonWrt for Unionman UNG00A

Unionman UNG00A GPON 光猫（Airoha AN7581）固件，基于
[pbs05/ponwrt](https://github.com/pbs05/ponwrt) 构建。

[![Build](https://img.shields.io/github/actions/workflow/status/zsyn666/ponwrt-ung00a/build-ung00a.yml?branch=master&style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/actions)
[![Release](https://img.shields.io/github/v/release/zsyn666/ponwrt-ung00a?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/releases)
[![License](https://img.shields.io/badge/license-GPL--2.0-blue?style=flat-square)](COPYING)

## 更新

- 内核：合入 AN7581 WAN IPv6 PPPoE 硬件流卸载修复（931 / 932）
  - 只有 `PPE_PKT_TYPE_BRIDGE` 报文才允许跌入二层子流，IPv6 三层路由报文不再被误绑成
    网桥子流（此前会把 PPPoE Session ID 抹成 `0xf` 并把 PSE_PORT 改写成 NPU 端口 6，直接黑洞）
  - 提交 IPv6 子流时保留 `AIROHA_FOE_MAC_PPPOE_ID`，不再清零 PPPoE 会话号
  - AN7581 的 IPv6 路由条目不再参与未经核实的 NPU 计数改写，避免 NPU 管线卡死
  - WAN MTU0/MTU1 与 PPE 发送帧长增加 16 字节余量，容纳 PPPoE 与双层 VLAN 开销
  - 网桥主设备（`br-lan`）出口通过 `br_fdb_find_port()` 解析成真实从端口，L3 流表不再被
    `airoha_is_valid_gdm_dev()` 以 `-EINVAL` 拒收
- 新增 LuCI 页面：`luci-app-airoha-npu`（SoC 频率与调频策略、NPU 状态与预留内存、
  Frame Engine 端口计数与 PSE 队列、PPE 流表、PLL 超频）
  - 跟随 7Dollar 主题：用主题自己的语义变量重绘，浅色/深色自动切换；色块改成圆角标签，
    流表地址列用等宽字体、数字对齐、隔行底色
  - 中文化：菜单项、页面内 78 条文案随 LuCI 语言切换（`airoha-npu.zh-cn.lmo` 随主包安装）
- 修复 LuCI 终端页：`libwebsockets` 从 5.1.0 钉回 4.5.8
  - 5.1.0 下 ttyd 1.7.7 起 context 后立即 `lws_context_destroy` 并退出，procd 重试 22 次后放弃；
    4.5.8 是实机上一版固件在用的组合。该库全树只有 ttyd（与未启用的 mosquitto LWS）依赖

## 硬件

| | |
|---|---|
| 型号 | Unionman UNG00A（电信定制） |
| SoC | Airoha AN7581，4× Cortex-A53，NPU 硬件卸载 |
| 内存 / 存储 | 428 MiB / 256 MiB NAND（UBI） |
| 网络 | XG-PON，4× LAN（lan1 为 2.5G），PPPoE |
| 设备 profile | `unionman_ung00a` |
| 内核 | Linux 6.18 |

## 截图

首页概览

![首页概览](docs/screenshots/dashboard.png)

接口状态

![接口状态](docs/screenshots/interfaces.png)

PON 状态

![PON 状态](docs/screenshots/pon-status.png)

登录页

![登录页](docs/screenshots/login.png)

## 软件包

| 分组 | 软件包 |
|---|---|
| 系统 | base-files, busybox, procd, ubus, uci, netifd, dnsmasq-full, odhcpd-ipv6only, firewall4, nftables-json, apk |
| PON | kmod-airoha-xpon, kmod-airoha-en7572, airoha-ponctl, airoha-pond, airoha-pon-debug, luci-app-pon, omci/oam 接口 |
| 网络 | kmod-nft-offload, kmod-nf-flow, kmod-tcp-bbr, kmod-wireguard, ppp, ppp-mod-pppoe, iptables-nft, ip6tables-nft, xtables-nft, ipset, miniupnpd-nftables, mwan3, udpxy, luci-app-iptv |
| 无线驱动 | kmod-cfg80211, kmod-mac80211, kmod-mt76-core, kmod-mt76-connac, kmod-mt7915e, kmod-mt7916-firmware, iw, wireless-regdb, hostapd-common（不含 wpad） |
| Web | luci, luci-mod-admin-full, luci-compat, luci-app-firewall, luci-app-package-manager, luci-app-ttyd, luci-app-udpxy, luci-app-upnp, luci-app-mwan3, luci-app-syncdial, luci-app-ramfree, luci-app-airoha-npu, luci-theme-bootstrap, luci-theme-7dollar, 中文语言包 |
| 工具 | bash, curl, wget-ssl, unzip, lua, ruby（含 psych/date/digest/enc/yaml/pstore/stringio/bigdecimal）, iperf3, tcpdump, conntrack, ethtool-full, i2c-tools, lscpu, ttyd, fitblk, fit-check-sign, nand-utils, ubi-utils, uboot-envtools, uhttpd |

镜像格式为 `sysupgrade.itb`，使用 `KERNEL_IN_UBI`，不产出 factory 镜像。

## 下载

[Releases](https://github.com/zsyn666/ponwrt-ung00a/releases)

| 文件 | 说明 |
|---|---|
| `PonWrt-<tag>-UNG00A-sysupgrade.itb` | 系统镜像 |
| `PonWrt-<tag>-UNG00A-recovery-initramfs.itb` | 内存救援镜像 |
| `PonWrt-<tag>-UNG00A-manifest.txt` | 软件包清单 |
| `PonWrt-<tag>-UNG00A-config.buildinfo` | 构建配置 |
| `sha256sums` | 校验和 |

## 安装

通过 U-Boot 刷入，它带 Web 恢复页面，并有本机型的预编译产物：

- U-Boot：[pbs05/uboot-an758x](https://github.com/pbs05/uboot-an758x)
- UNG00A 文件：[`an7581-unionman-ung00a-preloader.bin`、`an7581-unionman-ung00a-bl31-u-boot.fip`](https://github.com/pbs05/uboot-an758x/releases/latest)

安装与升级步骤见该项目文档。

## 注意

- 刷机前备份 PON 认证信息（LOID、SN、MAC、Vendor ID）与宽带账号。
- 镜像不含 `wpad`。需要开 AP 时在 `configs/ung00a.config` 加 `CONFIG_PACKAGE_wpad-openssl=y`
  后重新运行构建。

## 许可

GPL-2.0，见 [COPYING](COPYING)。
