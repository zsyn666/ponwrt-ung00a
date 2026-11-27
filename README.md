# PonWrt for Unionman UNG00A

PonWrt firmware images for the Unionman UNG00A GPON ONT (Airoha AN7581).
Built from [pbs05/ponwrt](https://github.com/pbs05/ponwrt); the package set matches the image already running on
the device, so an upgrade does not add or drop software.

[![Build](https://img.shields.io/github/actions/workflow/status/zsyn666/ponwrt-ung00a/build-ung00a.yml?branch=master&style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/actions)
[![Release](https://img.shields.io/github/v/release/zsyn666/ponwrt-ung00a?style=flat-square)](https://github.com/zsyn666/ponwrt-ung00a/releases)
[![License](https://img.shields.io/badge/license-GPL--2.0-blue?style=flat-square)](COPYING)

## Hardware

| | |
|---|---|
| Model | Unionman UNG00A (China Unicom) |
| SoC | Airoha AN7581, 4x Cortex-A53 |
| RAM / Storage | 428 MiB / 256 MiB NAND (UBI) |
| Network | XG-PON, 4x LAN (lan1 2.5G), PPPoE |
| Device profile | `unionman_ung00a` |
| Kernel | Linux 6.18 |

## Included

- LuCI web UI, Chinese translation, 7Dollar theme
- PPPoE, IPv6, firewall4 / nftables, hardware flow offload on the AN7581 NPU
- mwan3, udpxy, IPTV bridge, UPnP, ttyd, iperf3
- bash, curl, ruby, iptables-nft, tcpdump, ipset and the usual debugging tools

The image is `sysupgrade.itb` with `KERNEL_IN_UBI`. There is no factory image.

## Download

[Releases](https://github.com/zsyn666/ponwrt-ung00a/releases)

| File | |
|---|---|
| `PonWrt-<tag>-UNG00A-sysupgrade.itb` | system image |
| `PonWrt-<tag>-UNG00A-recovery-initramfs.itb` | RAM-only recovery image |
| `PonWrt-<tag>-UNG00A-manifest.txt` | package list |
| `sha256sums` | checksums |

## Install

Use the AN758x U-Boot, which supports this board and provides a web recovery page:

- U-Boot: [pbs05/uboot-an758x](https://github.com/pbs05/uboot-an758x)
- Prebuilt for UNG00A: [`an7581-unionman-ung00a-preloader.bin` and `an7581-unionman-ung00a-bl31-u-boot.fip`](https://github.com/pbs05/uboot-an758x/releases/latest)

Write the U-Boot, then upload `PonWrt-<tag>-UNG00A-sysupgrade.itb` from its web page. Follow the U-Boot
project's own documentation for the first installation and for later upgrades.

## Notes

- Keep a backup of the PON identity data (LOID, SN, MAC, vendor ID) before touching the flash.
- No `wpad` is included, matching the image currently on the device. Add `CONFIG_PACKAGE_wpad-openssl=y`
  to `configs/ung00a.config` if you want to run an access point.
- Upstream documentation: [README.PonWrt.md](README.PonWrt.md)

## Credits

[pbs05/ponwrt](https://github.com/pbs05/ponwrt) · [pbs05/uboot-an758x](https://github.com/pbs05/uboot-an758x) ·
[itsmaiGe/luci-theme-7dollar](https://github.com/itsmaiGe/luci-theme-7dollar) ·
[ImmortalWrt](https://github.com/immortalwrt/immortalwrt) · [OpenWrt](https://github.com/openwrt/openwrt)

GPL-2.0. See [COPYING](COPYING).
