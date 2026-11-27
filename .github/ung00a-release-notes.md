## PonWrt UNG00A 固件

Unionman UNG00A（Airoha AN7581，aarch64_cortex-a53）专用构建，源自 [pbs05/ponwrt](https://github.com/pbs05/ponwrt)。

### 产物

| 文件 | 用途 |
|---|---|
| `PonWrt-<tag>-UNG00A-sysupgrade.itb` | 系统升级镜像，已运行 OpenWrt/PonWrt 的设备用它刷 |
| `PonWrt-<tag>-UNG00A-recovery-initramfs.itb` | 内存救援镜像（不写 flash，用于救砖/试跑） |
| `PonWrt-<tag>-UNG00A-manifest.txt` | 镜像内软件包清单（对齐核对用） |
| `PonWrt-<tag>-UNG00A-config.buildinfo` | 本次构建的 kconfig 摘要 |
| `sha256sums` | 校验和 |

### 软件包

镜像的软件包集合对齐 `192.168.1.1` 上实机运行的固件（285 个包的快照），
两边差集在本次 Actions 运行的 Step Summary「UNG00A 软件包对齐报告」里有明细。

### 刷机

```sh
# 在 OpenWrt/PonWrt 上（sysupgrade.itb，KERNEL_IN_UBI，保留配置）
sysupgrade -v PonWrt-<tag>-UNG00A-sysupgrade.itb
```

> UNG00A 没有 factory 镜像（`IMAGES := sysupgrade.itb`），首次从厂商固件刷入需要
> U-Boot / 串口 / recovery initramfs 等入口，别指望直接刷这个 itb。

### 校验

```sh
sha256sum -c sha256sums
```
