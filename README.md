# PonWrt for Unionman UNG00A

Firmware images for the Unionman UNG00A GPON ONT (Airoha AN7581), built from
[pbs05/ponwrt](https://github.com/pbs05/ponwrt).

[![Build](https://img.shields.io/github/actions/workflow/status/zsyn666/ponwrt-ung00a/build-ung00a.yml?branch=master&style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/actions)
[![Release](https://img.shields.io/github/v/release/zsyn666/ponwrt-ung00a?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/releases)
[![License](https://img.shields.io/badge/license-GPL--2.0-blue?style=flat-square)](COPYING)

## Hardware

| | |
|---|---|
| Model | Unionman UNG00A (China Unicom) |
| SoC | Airoha AN7581, 4x Cortex-A53, NPU offload |
| RAM / Storage | 428 MiB / 256 MiB NAND (UBI) |
| Network | XG-PON, 4x LAN (lan1 2.5G), PPPoE |
| Device profile | `unionman_ung00a` |
| Kernel | Linux 6.18 |

## Packages

| Group | Packages |
|---|---|
| System | base-files, busybox, procd, ubus, uci, netifd, dnsmasq-full, odhcpd-ipv6only, firewall4, nftables-json, apk |
| PON | kmod-airoha-xpon, kmod-airoha-en7572, airoha-ponctl, airoha-pond, airoha-pon-debug, luci-app-pon, omci/oam interfaces |
| Network | kmod-nft-offload, kmod-nf-flow, kmod-tcp-bbr, kmod-wireguard, ppp, ppp-mod-pppoe, iptables-nft, ip6tables-nft, xtables-nft, ipset, miniupnpd-nftables, mwan3, udpxy, luci-app-iptv |
| Wi-Fi drivers | kmod-cfg80211, kmod-mac80211, kmod-mt76-core, kmod-mt76-connac, kmod-mt7915e, kmod-mt7916-firmware, iw, wireless-regdb, hostapd-common (no wpad) |
| Web | luci, luci-mod-admin-full, luci-compat, luci-app-firewall, luci-app-package-manager, luci-app-ttyd, luci-app-udpxy, luci-app-upnp, luci-app-mwan3, luci-app-syncdial, luci-app-ramfree, luci-app-airoha-npu, luci-theme-bootstrap, luci-theme-7dollar, Chinese translation |
| Tools | bash, curl, wget-ssl, unzip, lua, ruby (with psych/date/digest/enc/yaml/pstore/stringio/bigdecimal), iperf3, tcpdump, conntrack, ethtool-full, i2c-tools, lscpu, ttyd, fitblk, fit-check-sign, nand-utils, ubi-utils, uboot-envtools, uhttpd |

The image is `sysupgrade.itb` with `KERNEL_IN_UBI`; no factory image is produced.

## Download

[Releases](https://github.com/zsyn666/ponwrt-ung00a/releases)

| File | |
|---|---|
| `PonWrt-<tag>-UNG00A-sysupgrade.itb` | system image |
| `PonWrt-<tag>-UNG00A-recovery-initramfs.itb` | RAM-only recovery image |
| `PonWrt-<tag>-UNG00A-manifest.txt` | package list |
| `PonWrt-<tag>-UNG00A-config.buildinfo` | build configuration |
| `sha256sums` | checksums |

## Install

Flash from U-Boot, which has a web recovery page and prebuilt images for this board:

- U-Boot: [pbs05/uboot-an758x](https://github.com/pbs05/uboot-an758x)
- Files for UNG00A: [`an7581-unionman-ung00a-preloader.bin`, `an7581-unionman-ung00a-bl31-u-boot.fip`](https://github.com/pbs05/uboot-an758x/releases/latest)

Refer to that project for installation and upgrade instructions.

## Notes

- Back up the PON identity data (LOID, SN, MAC, vendor ID) and the broadband account before flashing.
- No `wpad` is included. For an access point, add `CONFIG_PACKAGE_wpad-openssl=y` to
  `configs/ung00a.config` and run the build workflow.

## License

GPL-2.0. See [COPYING](COPYING).
